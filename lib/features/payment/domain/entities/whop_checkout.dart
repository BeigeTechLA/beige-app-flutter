/// Backend-owned checkout. Pricing and charging stay on the server.
class WhopCheckout {
  const WhopCheckout({
    required this.accountId,
    required this.checkoutSessionId,
  });

  final String accountId;
  final String checkoutSessionId;

  factory WhopCheckout.fromJson(Map<String, dynamic> json) {
    final data = whopData(json);
    final account = data['account_id'];
    final session = data['checkout_session_id'];
    if (account is! String ||
        account.trim().isEmpty ||
        session is! String ||
        session.trim().isEmpty) {
      throw const FormatException('Incomplete Whop checkout session');
    }
    return WhopCheckout(accountId: account, checkoutSessionId: session);
  }

  Map<String, dynamic> toJson() => {
    'account_id': accountId,
    'checkout_session_id': checkoutSessionId,
  };
}

Map<String, dynamic> whopData(Map<String, dynamic> json) =>
    json['data'] is Map<String, dynamic>
    ? json['data'] as Map<String, dynamic>
    : json;
