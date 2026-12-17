/// Backend-owned checkout. Pricing and charging stay on the server.
///
/// [amountMinor] is the payable total in the currency's minor units (cents for
/// USD), as required by Whop Payments. It is null only for attempts saved
/// before pricing was stored; such attempts can resume but not take new cards.
class WhopCheckout {
  const WhopCheckout({
    required this.accountId,
    required this.checkoutSessionId,
    this.amountMinor,
    this.currency,
  });

  final String accountId;
  final String checkoutSessionId;
  final int? amountMinor;

  /// Lowercase ISO 4217 code, e.g. `usd`.
  final String? currency;

  bool get hasPricing => amountMinor != null && currency != null;

  /// Parses the `/paymentsheet` response, whose `amount` is in major units.
  factory WhopCheckout.fromJson(Map<String, dynamic> json) {
    final data = whopData(json);
    final currency = _parseCurrency(data['currency']);
    final amount = _parseMajorAmount(data['amount']);
    if (currency == null || amount == null) {
      throw const FormatException('Incomplete Whop checkout pricing');
    }
    return WhopCheckout(
      accountId: _requireId(data['account_id']),
      checkoutSessionId: _requireId(data['checkout_session_id']),
      amountMinor: toMinorUnits(amount, currency),
      currency: currency,
    );
  }

  /// Parses a locally saved attempt, whose amount is already in minor units.
  factory WhopCheckout.fromStoredJson(Map<String, dynamic> json) {
    final amount = json['amount_minor'];
    final currency = _parseCurrency(json['currency']);
    final hasAmount = amount is int && amount > 0;
    return WhopCheckout(
      accountId: _requireId(json['account_id']),
      checkoutSessionId: _requireId(json['checkout_session_id']),
      amountMinor: hasAmount && currency != null ? amount : null,
      currency: hasAmount && currency != null ? currency : null,
    );
  }

  Map<String, dynamic> toJson() => {
    'account_id': accountId,
    'checkout_session_id': checkoutSessionId,
    if (amountMinor != null) 'amount_minor': amountMinor,
    if (currency != null) 'currency': currency,
  };

  static String _requireId(Object? value) {
    if (value is! String || value.trim().isEmpty) {
      throw const FormatException('Incomplete Whop checkout session');
    }
    return value;
  }

  static String? _parseCurrency(Object? value) {
    if (value is! String) return null;
    final code = value.trim().toLowerCase();
    return RegExp(r'^[a-z]{3}$').hasMatch(code) ? code : null;
  }

  static num? _parseMajorAmount(Object? value) {
    final amount = value is num
        ? value
        : value is String
        ? num.tryParse(value.trim())
        : null;
    return amount != null && amount.isFinite && amount > 0 ? amount : null;
  }
}

const _zeroDecimalCurrencies = {
  'bif', 'clp', 'djf', 'gnf', 'jpy', 'kmf', 'krw', 'mga', //
  'pyg', 'rwf', 'ugx', 'vnd', 'vuv', 'xaf', 'xof', 'xpf',
};
const _threeDecimalCurrencies = {'bhd', 'jod', 'kwd', 'omr', 'tnd'};

/// Converts a major-unit amount (e.g. 10.00 USD) to minor units (1000).
int toMinorUnits(num amount, String currency) {
  final factor = _zeroDecimalCurrencies.contains(currency)
      ? 1
      : _threeDecimalCurrencies.contains(currency)
      ? 1000
      : 100;
  return (amount * factor).round();
}

Map<String, dynamic> whopData(Map<String, dynamic> json) =>
    json['data'] is Map<String, dynamic>
    ? json['data'] as Map<String, dynamic>
    : json;
