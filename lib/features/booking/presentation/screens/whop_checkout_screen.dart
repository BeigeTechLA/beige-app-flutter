import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_wkwebview/webview_flutter_wkwebview.dart';
import '../../../../config/env.dart';
import '../../../payment/presentation/providers/payment_providers.dart';
import '../../../payment/presentation/providers/whop_checkout_notifier.dart';

enum WhopCheckoutResult { confirmed, dismissed }

/// NSURLErrorCancelled and WebKitErrorFrameLoadInterruptedByPolicyChange.
const _benignErrorCodes = {-999, 102};

class WhopCheckoutScreen extends ConsumerStatefulWidget {
  const WhopCheckoutScreen({
    super.key,
    required this.bookingId,
    required this.fullName,
    required this.email,
    required this.phone,
  });
  final int bookingId;
  final String fullName;
  final String email;
  final String phone;

  @override
  ConsumerState<WhopCheckoutScreen> createState() => _WhopCheckoutScreenState();
}

class _WhopCheckoutScreenState extends ConsumerState<WhopCheckoutScreen>
    with WidgetsBindingObserver {
  WhopCheckoutNotifier? _checkout;
  WebViewController? _web;
  Timer? _loadDeadline;
  bool _loading = true;
  bool _loadError = false;
  bool _finished = false;
  bool _authRunning = false;
  bool _hostAvailable = false;
  bool _foreground = true;
  String? _initializationError;
  String? _elementLoadError;
  bool _pageInitialized = false;
  late final String _bridgeKey = base64UrlEncode(
    List<int>.generate(24, (_) => Random.secure().nextInt(256)),
  );
  late final String _returnUrl = Uri.parse(
    Env.apiUrl,
  ).resolve('/payment/whop/return').toString();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Never silently use sandbox payments for production bookings.
    if (Env.current == Environment.prod) {
      _initializationError =
          'Checkout is not available yet. Please contact support.';
      return;
    }
    try {
      _checkout = WhopCheckoutNotifier(
        bookingId: widget.bookingId,
        repository: ref.read(paymentRepositoryProvider),
        store: ref.read(whopAttemptStoreProvider),
      )..addListener(_changed);
      _checkout!.initialize();
    } catch (_) {
      _initializationError = 'Please sign in again before starting checkout.';
    }
  }

  void _changed() {
    if (!mounted || _finished) return;
    final checkout = _checkout!;
    if (checkout.phase == WhopCheckoutPhase.confirmed) {
      _finished = true;
      context.pop(WhopCheckoutResult.confirmed);
      return;
    }
    if (checkout.phase == WhopCheckoutPhase.cardEntry && _web == null) {
      _loadCard();
    }
    if (checkout.phase == WhopCheckoutPhase.authenticating && !_authRunning) {
      if (_web == null || !_hostAvailable) {
        // Recovered authentication requires the SDK host but never fresh card entry.
        _loadCard();
      } else if (!_loading && !_loadError) {
        _authenticate();
      }
    }
    setState(() {});
  }

  Future<void> _loadCard() async {
    if (kDebugMode) {
      debugPrint('[Whop] Checkout HTML: assets/payment/whop_checkout.html');
      debugPrint('[Whop] Return/base URL: $_returnUrl');
      final checkout = _checkout?.checkout;
      debugPrint(
        '[Whop] Pricing: amount=${checkout?.amountMinor} '
        'currency=${checkout?.currency}',
      );
      debugPrint(
        '[Whop] SDK URL: https://cdn.whop.com/elements/amber/elements.js',
      );
    }
    _loading = true;
    _hostAvailable = false;
    _loadError = false;
    _elementLoadError = null;
    _pageInitialized = false;
    final controller = WebViewController();
    _web = controller;
    _loadDeadline?.cancel();
    _loadDeadline = Timer(const Duration(seconds: 30), () {
      if (!mounted || controller != _web) return;
      if (kDebugMode) debugPrint('[Whop] Card readiness timed out after 30s');
      if (_pageInitialized && !_checkout!.submitted) {
        _showElementError('Card details are taking too long to load.');
      } else {
        _showLoadError();
      }
    });
    try {
      // Debug only: lets Safari Web Inspector attach to the checkout WebView.
      final platform = controller.platform;
      if (kDebugMode && platform is WebKitWebViewController) {
        await platform.setInspectable(true);
      }
      await controller.setJavaScriptMode(JavaScriptMode.unrestricted);
      await controller.addJavaScriptChannel(
        'WhopBridge',
        onMessageReceived: (event) {
          if (!mounted || _finished || controller != _web) return;
          try {
            final message = jsonDecode(event.message);
            if (message is! Map ||
                message['bridgeKey'] != _bridgeKey ||
                message['checkoutId'] !=
                    _checkout!.checkout!.checkoutSessionId) {
              return;
            }
            switch (message['type']) {
              case 'ready':
                _loadDeadline?.cancel();
                setState(() {
                  _loading = false;
                  _loadError = false;
                  _hostAvailable = true;
                  _elementLoadError = null;
                });
                if (_checkout!.phase == WhopCheckoutPhase.authenticating) {
                  _authenticate();
                }
              case 'token':
                if (message['token'] is String) {
                  _checkout!.confirm(message['token'] as String);
                }
              case 'loadError':
                _showLoadError();
              case 'elementError':
                if (kDebugMode) {
                  debugPrint(
                    '[Whop] Element failure: ${message['element']} '
                    'code=${message['code']}',
                  );
                }
                if (!_checkout!.submitted) {
                  _showElementError('A payment field could not load.');
                }
              case 'authenticationFinished':
                _authRunning = false;
                _checkout!.authenticationFinished();
            }
          } catch (_) {
            /* Ignore malformed or unrelated frame messages. */
          }
        },
      );
      // onPageFinished is needed: the remote SDK must load before initialization.
      await controller.setNavigationDelegate(
        NavigationDelegate(
          onNavigationRequest: _navigation,
          onPageFinished: (url) async {
            if (!mounted ||
                controller != _web ||
                (url != 'about:blank' && url != _returnUrl)) {
              return;
            }
            final config = {
              'accountId': _checkout!.checkout!.accountId,
              'checkoutSessionId': _checkout!.checkout!.checkoutSessionId,
              'amount': _checkout!.checkout!.amountMinor,
              'currency': _checkout!.checkout!.currency,
              'bridgeKey': _bridgeKey,
              'returnUrl': _returnUrl,
              'resumeOnly': _checkout!.submitted,
              'fullName': widget.fullName,
              'email': widget.email,
              'phone': widget.phone,
            };
            try {
              await controller.runJavaScript(
                'window.BeigeWhop.initialize(${jsonEncode(config)});',
              );
              if (mounted && controller == _web) _pageInitialized = true;
            } catch (_) {
              _showLoadError();
            }
          },
          onWebResourceError: (error) {
            if (!mounted || controller != _web) return;
            if (kDebugMode) {
              // Omit query strings, which may contain payment credentials.
              final uri = Uri.tryParse(error.url ?? '');
              final location =
                  uri != null &&
                      (uri.scheme == 'https' || uri.scheme == 'http') &&
                      uri.host.isNotEmpty
                  ? '${uri.origin}${uri.path}'
                  : 'local or unknown resource';
              debugPrint(
                '[Whop] Web resource error ${error.errorCode}: '
                '$location (mainFrame=${error.isForMainFrame})',
              );
            }
            // iOS reports navigations we prevent (102) or that are superseded
            // (-999) as main-frame errors; neither means the page failed.
            if (_benignErrorCodes.contains(error.errorCode)) return;
            if (error.isForMainFrame == true) _showLoadError();
          },
          onHttpError: (error) {
            if (!kDebugMode || controller != _web) return;
            final uri = error.response?.uri ?? error.request?.uri;
            final location =
                uri != null &&
                    (uri.scheme == 'https' || uri.scheme == 'http') &&
                    uri.host.isNotEmpty
                ? '${uri.origin}${uri.path}'
                : 'unknown resource';
            debugPrint('[Whop] HTTP ${error.response?.statusCode}: $location');
          },
        ),
      );
      if (!mounted) return;
      final html = await DefaultAssetBundle.of(
        context,
      ).loadString('assets/payment/whop_checkout.html');
      if (!mounted) return;
      await controller.loadHtmlString(html, baseUrl: _returnUrl);
    } catch (_) {
      _showLoadError();
    }
    if (mounted) setState(() {});
  }

  NavigationDecision _navigation(NavigationRequest request) {
    final uri = Uri.tryParse(request.url);
    final callback = Uri.parse(_returnUrl);
    if (uri != null &&
        uri.scheme == callback.scheme &&
        uri.host == callback.host &&
        uri.path == callback.path &&
        uri.hasQuery) {
      _authRunning = false;
      _checkout!.authenticationFinished();
      return NavigationDecision.prevent;
    }
    if (!request.isMainFrame) {
      // Payment SDK frames may be created from srcdoc, blob or data documents.
      final scheme = uri?.scheme;
      return scheme == 'https' ||
              scheme == 'blob' ||
              scheme == 'data' ||
              request.url == 'about:blank' ||
              request.url == 'about:srcdoc'
          ? NavigationDecision.navigate
          : NavigationDecision.prevent;
    }
    if (_authRunning && uri?.scheme == 'https' && request.url != _returnUrl) {
      _hostAvailable = false;
      return NavigationDecision.navigate;
    }
    return request.url == 'about:blank' || request.url == _returnUrl
        ? NavigationDecision.navigate
        : NavigationDecision.prevent;
  }

  Future<void> _authenticate() async {
    if (!_foreground ||
        _authRunning ||
        _checkout?.clientSecret == null ||
        _web == null) {
      return;
    }
    _authRunning = true;
    try {
      await _web!.runJavaScript(
        'window.BeigeWhop.authenticate(${jsonEncode(_checkout!.clientSecret)});',
      );
    } catch (_) {
      _authRunning = false;
      _checkout?.authenticationFinished();
    }
  }

  void _showLoadError() {
    if (!mounted) return;
    _loadDeadline?.cancel();
    setState(() {
      _loading = false;
      _loadError = true;
    });
    if (_checkout?.submitted == true) _checkout!.authenticationFinished();
  }

  void _showElementError(String message) {
    _loadDeadline?.cancel();
    setState(() {
      _loading = false;
      _elementLoadError = message;
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    _checkout?.setActive(_foreground);
    if (_foreground && _checkout != null) _changed();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _loadDeadline?.cancel();
    _checkout?.removeListener(_changed);
    _checkout?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final phase = _checkout?.phase;
    final showCard =
        phase == WhopCheckoutPhase.cardEntry ||
        phase == WhopCheckoutPhase.authenticating;
    return Scaffold(
      appBar: AppBar(title: const Text('Checkout')),
      body: SafeArea(
        child: _initializationError != null
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(_initializationError!),
                ),
              )
            : Stack(
                children: [
                  if (_web != null)
                    Positioned.fill(
                      child: Offstage(
                        offstage: !showCard || _loadError,
                        child: WebViewWidget(controller: _web!),
                      ),
                    ),
                  if (showCard && !_loadError && _loading)
                    const Center(child: CircularProgressIndicator()),
                  if (showCard &&
                      !_loadError &&
                      !_checkout!.submitted &&
                      _elementLoadError != null)
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      child: Material(
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                _elementLoadError!,
                                textAlign: TextAlign.center,
                              ),
                              TextButton(
                                onPressed: _loadCard,
                                child: const Text('Reload checkout'),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  if (!showCard || _loadError)
                    Center(
                      child: SingleChildScrollView(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (phase == WhopCheckoutPhase.loading ||
                                  phase == WhopCheckoutPhase.confirming ||
                                  phase == WhopCheckoutPhase.polling)
                                const CircularProgressIndicator(),
                              const SizedBox(height: 24),
                              Text(
                                _loadError && !_checkout!.submitted
                                    ? 'Unable to load secure checkout. Check your connection and try again.'
                                    : _checkout?.message ??
                                          (phase == WhopCheckoutPhase.confirming
                                              ? 'Submitting your payment…'
                                              : 'Preparing secure checkout…'),
                                textAlign: TextAlign.center,
                              ),
                              if (_loadError && !_checkout!.submitted)
                                TextButton(
                                  onPressed: _loadCard,
                                  child: const Text('Reload checkout'),
                                ),
                              if (phase == WhopCheckoutPhase.pending &&
                                  _checkout!.canCheckStatus)
                                TextButton(
                                  onPressed: _checkout!.checkStatus,
                                  child: const Text('Check status'),
                                ),
                              if (phase == WhopCheckoutPhase.pending &&
                                  _checkout!.clientSecret != null)
                                TextButton(
                                  onPressed: _checkout!.retryAuthentication,
                                  child: const Text('Complete authentication'),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
      ),
    );
  }
}
