import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../domain/entities/whop_checkout.dart';

class WhopAttempt {
  const WhopAttempt({
    required this.checkout,
    this.submitted = false,
    this.paymentId,
  });
  final WhopCheckout checkout;
  final bool submitted;
  final String? paymentId;

  Map<String, dynamic> toJson() => {
    ...checkout.toJson(),
    'submitted': submitted,
    'paymentId': paymentId,
  };

  factory WhopAttempt.fromJson(Map<String, dynamic> json) => WhopAttempt(
    checkout: WhopCheckout.fromStoredJson(json),
    submitted: json['submitted'] == true,
    paymentId: json['paymentId'] as String?,
  );
}

/// No tokens/card data. Records are scoped by API environment, user and booking.
/// Retain even confirmed attempts: returning to review must never start a charge.
class WhopAttemptStore {
  WhopAttemptStore(this.preferences, this.scope);
  final SharedPreferences preferences;
  final String scope;
  String _key(int bookingId) => 'whop_attempt:$scope:$bookingId';

  WhopAttempt? read(int bookingId) {
    final raw = preferences.getString(_key(bookingId));
    if (raw == null) return null;
    // Corrupt recovery data must block a new payment, not silently discard it.
    return WhopAttempt.fromJson(jsonDecode(raw) as Map<String, dynamic>);
  }

  Future<void> write(int bookingId, WhopAttempt attempt) async {
    if (!await preferences.setString(
      _key(bookingId),
      jsonEncode(attempt.toJson()),
    )) {
      throw StateError('Unable to save payment recovery details');
    }
  }
}
