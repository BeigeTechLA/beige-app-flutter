import 'dart:convert';
import 'dart:typed_data';
import 'package:beige/config/env.dart';
import 'package:beige/core/network/dio_client.dart';
import 'package:beige/features/payment/data/datasources/payment_remote_datasource.dart';
import 'package:beige/features/payment/data/repositories/payment_repository_impl.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

class RecordingAdapter implements HttpClientAdapter {
  final requests = <RequestOptions>[];
  Map<String, dynamic> response = {};
  int status = 200;
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    return ResponseBody.fromString(
      jsonEncode(response),
      status,
      headers: {
        Headers.contentTypeHeader: ['application/json'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  late RecordingAdapter adapter;
  late DioClient client;
  late PaymentRepositoryImpl repository;
  setUp(() {
    Env.init(Environment.dev);
    client = DioClient(getToken: () async => 'test-token');
    adapter = RecordingAdapter();
    client.dio.httpClientAdapter = adapter;
    repository = PaymentRepositoryImpl(PaymentRemoteDataSource(client));
  });
  tearDown(() => client.dio.close());

  test(
    'paymentsheet sends whop and preserves authenticated API prefix',
    () async {
      adapter.response = {
        'data': {
          'account_id': 'biz_test',
          'checkout_session_id': 'ch_test',
          'amount': 520,
          'currency': 'usd',
        },
      };
      final result = await repository.createWhopCheckout(bookingId: 42);
      expect(result.isRight(), isTrue);
      final checkout = result.getOrElse(() => throw StateError('no session'));
      expect(checkout.amountMinor, 52000);
      expect(checkout.currency, 'usd');
      final request = adapter.requests.single;
      expect(request.uri.path, '/api/bookings/42/paymentsheet');
      expect(request.method, 'POST');
      expect(request.data, {'payment_method': 'whop'});
      expect(request.headers['Authorization'], 'Bearer test-token');
      expect(request.extra['skipRetry'], isTrue);
    },
  );

  test('confirmation sends only token and returns paymentId', () async {
    adapter.response = {
      'data': {'paymentId': 'pay_test'},
    };
    final result = await repository.confirmWhopPayment(
      checkoutId: 'ch_test',
      confirmationToken: 'ctok_test',
    );
    expect(result.fold((_) => null, (value) => value.paymentId), 'pay_test');
    final request = adapter.requests.single;
    expect(request.uri.path, '/api/payment/whop/sandbox/ch_test/confirm');
    expect(request.data, {'confirmation_token': 'ctok_test'});
    expect(request.extra['skipRetry'], isTrue);
  });

  test('status passes payment ID as query parameter', () async {
    adapter.response = {
      'data': {'confirmed': true},
    };
    final result = await repository.getWhopPaymentStatus(
      checkoutId: 'ch_test',
      paymentId: 'pay_test',
    );
    expect(result.fold((_) => false, (value) => value.confirmed), isTrue);
    final request = adapter.requests.single;
    expect(request.method, 'GET');
    expect(request.uri.path, '/api/payment/whop/sandbox/ch_test/status');
    expect(request.uri.queryParameters, {'payment_id': 'pay_test'});
  });

  test('confirmation 500 is never automatically replayed', () async {
    adapter.status = 500;
    final result = await repository.confirmWhopPayment(
      checkoutId: 'ch_test',
      confirmationToken: 'ctok_test',
    );
    expect(result.isLeft(), isTrue);
    expect(adapter.requests, hasLength(1));
  });

  test('structured decline is retained on 402', () async {
    adapter.status = 402;
    adapter.response = {
      'data': {'status': 'failed', 'paymentId': 'pay_test'},
    };
    final result = await repository.confirmWhopPayment(
      checkoutId: 'ch_test',
      confirmationToken: 'ctok_test',
    );
    expect(
      result.fold((_) => false, (value) => value.isTerminalFailure),
      isTrue,
    );
  });

  test('HTTP status failure cannot authorize success', () async {
    adapter.status = 401;
    adapter.response = {
      'data': {'confirmed': true},
    };
    final result = await repository.getWhopPaymentStatus(
      checkoutId: 'ch_test',
      paymentId: 'pay_test',
    );
    expect(result.isLeft(), isTrue);
  });
}
