import 'package:flutter/foundation.dart';
import '../../data/whop_attempt_store.dart';
import '../../domain/entities/whop_checkout.dart';
import '../../domain/repositories/payment_repository.dart';
import 'checkout_status_poller.dart';

enum WhopCheckoutPhase {
  loading,
  cardEntry,
  confirming,
  authenticating,
  polling,
  pending,
  confirmed,
  failed,
  unavailable,
}

/// One owner for confirmation and verification, shared by both booking flows.
class WhopCheckoutNotifier extends ChangeNotifier {
  WhopCheckoutNotifier({
    required this.bookingId,
    required this.repository,
    required this.store,
    this.pollInterval = const Duration(seconds: 3),
    this.pollTimeout = const Duration(minutes: 2),
  });

  final int bookingId;
  final PaymentRepository repository;
  final WhopAttemptStore store;
  final Duration pollInterval;
  final Duration pollTimeout;
  WhopCheckoutPhase phase = WhopCheckoutPhase.loading;
  String? message;
  WhopAttempt? _attempt;
  String? clientSecret;
  WhopCheckout? get checkout => _attempt?.checkout;
  bool get submitted => _attempt?.submitted == true;
  bool get canCheckStatus => _attempt?.paymentId != null;
  bool _disposed = false;
  bool _started = false;
  bool _active = true;
  bool _checking = false;
  bool _authenticationAttempted = false;
  int _generation = 0;
  CheckoutStatusPoller? _poller;

  void _set(WhopCheckoutPhase next, [String? text]) {
    if (_disposed) return;
    phase = next;
    message = text;
    notifyListeners();
  }

  Future<void> initialize() async {
    if (_started || _disposed) return;
    _started = true;
    try {
      _attempt = store.read(bookingId);
      // Attempts saved before pricing was stored cannot seed the card element.
      // Nothing was submitted, so a fresh checkout cannot double charge.
      final stale =
          _attempt?.submitted == false &&
          _attempt?.checkout.hasPricing == false;
      if (_attempt == null || stale) {
        final result = await repository.createWhopCheckout(
          bookingId: bookingId,
        );
        if (_disposed) return;
        final session = result.fold((_) => null, (value) => value);
        if (session == null) {
          _set(
            WhopCheckoutPhase.unavailable,
            'Unable to start checkout. Please return and try again.',
          );
          return;
        }
        _attempt = WhopAttempt(checkout: session);
        await store.write(bookingId, _attempt!);
      }
      if (_disposed) return;
      if (submitted) {
        checkStatus();
      } else {
        _set(WhopCheckoutPhase.cardEntry);
      }
    } catch (_) {
      _set(
        WhopCheckoutPhase.unavailable,
        'Unable to recover checkout details. Please contact support before paying again.',
      );
    }
  }

  Future<void> confirm(String token) async {
    if (_disposed ||
        phase != WhopCheckoutPhase.cardEntry ||
        submitted ||
        !RegExp(r'^ctok_[A-Za-z0-9_-]+$').hasMatch(token)) {
      return;
    }
    _set(WhopCheckoutPhase.confirming);
    _attempt = WhopAttempt(checkout: checkout!, submitted: true);
    try {
      // Save the submission marker BEFORE sending: an interrupted response
      // must not enable another charge on reopening checkout.
      await store.write(bookingId, _attempt!);
    } catch (_) {
      _set(
        WhopCheckoutPhase.unavailable,
        'Unable to save checkout details. No payment was submitted.',
      );
      return;
    }
    if (_disposed) return;
    final result = await repository.confirmWhopPayment(
      checkoutId: checkout!.checkoutSessionId,
      confirmationToken: token,
    );
    final response = result.fold((_) => null, (value) => value);
    if (response?.paymentId != null) {
      _attempt = WhopAttempt(
        checkout: checkout!,
        submitted: true,
        paymentId: response!.paymentId,
      );
      // Persist even if the screen was closed during the request.
      try {
        await store.write(bookingId, _attempt!);
      } catch (_) {
        // The pre-submit marker still prevents a second payment after restart.
      }
    }
    if (_disposed) return;
    // Confirmation responses never authorize success, even confirmed:true.
    if (response?.requiresAction == true && response?.clientSecret != null) {
      clientSecret = response!.clientSecret;
      _set(WhopCheckoutPhase.authenticating);
      return;
    }
    if (response?.paymentId != null) {
      _set(WhopCheckoutPhase.pending);
      checkStatus();
      return;
    }
    if (response == null) {
      _set(
        WhopCheckoutPhase.pending,
        'Payment status unavailable. We could not confirm the payment response. Please check status later; do not submit payment again.',
      );
      return;
    }
    if (response.requiresAction && response.clientSecret == null) {
      _set(
        WhopCheckoutPhase.pending,
        'Payment processing. Additional authentication details are unavailable. Please check status later.',
      );
      return;
    }
    // A confirm response does not prove webhook confirmation. Poll only when
    // it gives us the payment ID required by the current status endpoint.
    if (response.paymentId == null) {
      _set(
        WhopCheckoutPhase.pending,
        'Payment status unavailable. Please check status later; do not submit payment again.',
      );
      return;
    }
    checkStatus();
  }

  void authenticationFinished() {
    if (phase != WhopCheckoutPhase.authenticating) return;
    _authenticationAttempted = true;
    clientSecret = null;
    checkStatus();
  }

  void retryAuthentication() {
    if (phase != WhopCheckoutPhase.pending || clientSecret == null) return;
    _authenticationAttempted = false;
    _set(WhopCheckoutPhase.authenticating);
  }

  void checkStatus() {
    if (_disposed ||
        !_active ||
        phase == WhopCheckoutPhase.confirmed ||
        phase == WhopCheckoutPhase.confirming) {
      return;
    }
    _stopPolling();
    if (!canCheckStatus) {
      _set(
        WhopCheckoutPhase.pending,
        'Your payment outcome is not available yet. Please contact support with booking #$bookingId before paying again.',
      );
      return;
    }
    final generation = _generation;
    _set(WhopCheckoutPhase.polling, 'Confirming your payment…');
    _poller = CheckoutStatusPoller(
      interval: pollInterval,
      timeout: pollTimeout,
      immediate: true,
      isPaid: () async {
        if (_checking || _disposed || !_active || generation != _generation) {
          return false;
        }
        _checking = true;
        try {
          final result = await repository.getWhopPaymentStatus(
            checkoutId: checkout!.checkoutSessionId,
            paymentId: _attempt!.paymentId!,
          );
          if (_disposed || !_active || generation != _generation) return false;
          return result.fold<bool>((_) => false, (status) {
            if (status.confirmed) return true;
            // Current status contract only has confirmed true/false. False
            // always means keep waiting; terminal outcomes are not exposed.
            return false;
          });
        } finally {
          _checking = false;
        }
      },
      onPaid: () => _set(WhopCheckoutPhase.confirmed),
      onTimeout: () {
        _generation++;
        _set(
          WhopCheckoutPhase.pending,
          'Still confirming your payment. Check status again shortly.',
        );
      },
    )..start();
  }

  void setActive(bool active) {
    _active = active;
    if (!active) {
      _stopPolling();
    } else if (submitted &&
        phase != WhopCheckoutPhase.confirming &&
        phase != WhopCheckoutPhase.authenticating &&
        phase != WhopCheckoutPhase.failed) {
      checkStatus();
    }
  }

  void _stopPolling() {
    _generation++;
    _poller?.stop();
  }

  @override
  void dispose() {
    _disposed = true;
    _stopPolling();
    super.dispose();
  }
}
