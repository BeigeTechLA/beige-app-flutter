import 'package:dio/dio.dart';

import '../../../../core/network/api_endpoints.dart';
import '../../../../core/network/dio_client.dart';

/// Raw API calls for payment operations.
class PaymentRemoteDataSource {
  final DioClient _dioClient;

  PaymentRemoteDataSource(this._dioClient);

  /// GET payment
  Future<Map<String, dynamic>> getSavedPaymentMethods() async {
    final response = await _dioClient.dio.get(ApiEndpoints.payment);
    return response.data as Map<String, dynamic>;
  }

  /// POST bookings/{bookingId}/paymentsheet
  Future<Map<String, dynamic>> createPaymentSheet({
    required int bookingId,
    Map<String, dynamic>? data,
  }) async {
    final response = await _dioClient.dio.post(
      '${ApiEndpoints.bookings}/$bookingId/paymentsheet',
      data: data ?? {'payment_method': 'whop'},
      options: Options(extra: {'skipRetry': true}),
    );
    return response.data as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> confirmWhopPayment({
    required String checkoutId,
    required String confirmationToken,
  }) async {
    final response = await _dioClient.dio.post(
      ApiEndpoints.whopConfirm(checkoutId),
      data: {'confirmation_token': confirmationToken},
      options: Options(
        extra: {'skipRetry': true},
        // Preserve structured decline/authentication data on client errors.
        validateStatus: (status) =>
            status != null && status >= 200 && status < 500,
      ),
    );
    return response.data as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> getWhopPaymentStatus({
    required String checkoutId,
    required String paymentId,
  }) async {
    final response = await _dioClient.dio.get(
      ApiEndpoints.whopStatus(checkoutId),
      queryParameters: {'payment_id': paymentId},
      // The checkout poller owns retries and its deadline.
      options: Options(extra: {'skipRetry': true}),
    );
    return response.data as Map<String, dynamic>;
  }

  /// PUT bookings/{bookingId}/payment
  Future<Map<String, dynamic>> updatePaymentInfo({
    required int bookingId,
    required Map<String, dynamic> data,
  }) async {
    final response = await _dioClient.dio.put(
      '${ApiEndpoints.bookings}/$bookingId/payment',
      data: data,
    );
    return response.data as Map<String, dynamic>;
  }

  /// POST payment/{bookingId}/stripe/confirm
  Future<Map<String, dynamic>> confirmStripePayment({
    required int bookingId,
    required String paymentIntentId,
  }) async {
    final response = await _dioClient.dio.post(
      '${ApiEndpoints.payment}/$bookingId/stripe/confirm',
      data: {'payment_intent_id': paymentIntentId},
    );
    return response.data as Map<String, dynamic>;
  }
}
