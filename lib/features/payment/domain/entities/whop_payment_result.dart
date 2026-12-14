import 'whop_checkout.dart';

/// Unknown/missing statuses remain pending. Only the literal boolean true
/// from the status endpoint authorizes booking success.
class WhopPaymentResult {
  const WhopPaymentResult({
    this.paymentId,
    this.confirmed = false,
    this.status = '',
    this.clientSecret,
  });

  final String? paymentId;
  final bool confirmed;
  final String status;
  // Ephemeral authentication credential. Never persisted or logged.
  final String? clientSecret;

  bool get requiresAction => status == 'requires_action';
  bool get isTerminalFailure =>
      !confirmed &&
      const {'failed', 'canceled', 'cancelled', 'expired'}.contains(status);

  factory WhopPaymentResult.fromJson(Map<String, dynamic> json) {
    final data = whopData(json);
    String? value(Object? v) => v is String && v.trim().isNotEmpty ? v : null;
    return WhopPaymentResult(
      paymentId: value(data['paymentId']),
      confirmed: data['confirmed'] == true,
      status: value(data['status'])?.toLowerCase() ?? '',
      clientSecret: value(data['client_secret']) ?? value(data['clientSecret']),
    );
  }
}
