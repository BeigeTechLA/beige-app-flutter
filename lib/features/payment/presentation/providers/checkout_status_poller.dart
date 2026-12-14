import 'dart:async';

/// Watches for backend-confirmed payment when hosted checkout does not redirect.
/// Schedules after each request so slow requests never overlap.
class CheckoutStatusPoller {
  CheckoutStatusPoller({
    required this.isPaid,
    required this.onPaid,
    this.onTimeout,
    this.interval = const Duration(seconds: 3),
    this.timeout = const Duration(minutes: 2),
    this.immediate = false,
  });

  final Future<bool> Function() isPaid;
  final void Function() onPaid;
  final void Function()? onTimeout;
  final Duration interval;
  final Duration timeout;
  final bool immediate;
  Timer? _timer;
  Timer? _deadline;
  bool _stopped = false;
  bool _started = false;

  void start() {
    if (_stopped || _started) return;
    _started = true;
    _deadline = Timer(timeout, () {
      stop();
      onTimeout?.call();
    });
    if (immediate) {
      _check();
    } else {
      _schedule();
    }
  }

  void _schedule() {
    _timer = Timer(interval, _check);
  }

  Future<void> _check() async {
    try {
      final paid = await isPaid();
      if (_stopped) return;
      if (paid) {
        stop();
        onPaid();
        return;
      }
    } catch (_) {
      // A transient status request failure must not interrupt card entry.
    }
    if (!_stopped) _schedule();
  }

  void stop() {
    _stopped = true;
    _timer?.cancel();
    _deadline?.cancel();
  }
}
