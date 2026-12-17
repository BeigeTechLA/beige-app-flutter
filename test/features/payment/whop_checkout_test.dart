import 'dart:async';
import 'package:beige/core/network/exceptions/app_exception.dart';
import 'package:beige/features/payment/data/whop_attempt_store.dart';
import 'package:beige/features/payment/domain/entities/whop_checkout.dart';
import 'package:beige/features/payment/domain/entities/whop_payment_result.dart';
import 'package:beige/features/payment/domain/repositories/payment_repository.dart';
import 'package:beige/features/payment/presentation/providers/whop_checkout_notifier.dart';
import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

class MockRepository extends Mock implements PaymentRepository {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const session = WhopCheckout(
    accountId: 'biz_test',
    checkoutSessionId: 'ch_test',
    amountMinor: 52000,
    currency: 'usd',
  );
  late MockRepository repo;
  late WhopAttemptStore store;
  late WhopCheckoutNotifier controller;
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    store = WhopAttemptStore(
      await SharedPreferences.getInstance(),
      'dev:user1',
    );
    repo = MockRepository();
    when(
      () => repo.createWhopCheckout(bookingId: 5),
    ).thenAnswer((_) async => const Right(session));
    when(
      () => repo.confirmWhopPayment(
        checkoutId: 'ch_test',
        confirmationToken: any(named: 'confirmationToken'),
      ),
    ).thenAnswer(
      (_) async => const Right(WhopPaymentResult(paymentId: 'pay_test')),
    );
    when(
      () => repo.getWhopPaymentStatus(
        checkoutId: 'ch_test',
        paymentId: 'pay_test',
      ),
    ).thenAnswer((_) async => const Right(WhopPaymentResult()));
    controller = WhopCheckoutNotifier(
      bookingId: 5,
      repository: repo,
      store: store,
      pollInterval: const Duration(seconds: 3),
      pollTimeout: const Duration(seconds: 12),
    );
  });
  tearDown(() => controller.dispose());

  void testCheckout(String name, Future<void> Function(WidgetTester) body) {
    testWidgets(name, (tester) async {
      try {
        await body(tester);
      } finally {
        controller.setActive(false);
        await tester.pump();
      }
    });
  }

  test('session rejects missing fields and unwraps data', () {
    expect(() => WhopCheckout.fromJson({'data': {}}), throwsFormatException);
    expect(
      WhopCheckout.fromJson({
        'data': {...session.toJson(), 'amount': 520},
      }).accountId,
      'biz_test',
    );
  });

  group('pricing', () {
    Map<String, dynamic> sheet(Object? amount, Object? currency) => {
      'data': {
        'account_id': 'biz_test',
        'checkout_session_id': 'ch_test',
        'amount': amount,
        'currency': currency,
      },
    };

    test('converts major-unit amount to minor units', () {
      final checkout = WhopCheckout.fromJson(sheet(520, 'usd'));
      expect(checkout.amountMinor, 52000);
      expect(checkout.currency, 'usd');
      expect(WhopCheckout.fromJson(sheet(10.00, 'usd')).amountMinor, 1000);
      expect(WhopCheckout.fromJson(sheet('19.99', 'USD')).amountMinor, 1999);
    });

    test('respects zero- and three-decimal currencies', () {
      expect(toMinorUnits(1500, 'jpy'), 1500);
      expect(toMinorUnits(1.5, 'kwd'), 1500);
    });

    test('rejects missing, zero or invalid pricing', () {
      for (final data in [
        sheet(null, 'usd'),
        sheet(520, null),
        sheet(0, 'usd'),
        sheet(-5, 'usd'),
        sheet('abc', 'usd'),
        sheet(520, 'dollars'),
      ]) {
        expect(() => WhopCheckout.fromJson(data), throwsFormatException);
      }
    });

    test('stored attempt round-trips minor units without reconverting', () {
      final restored = WhopCheckout.fromStoredJson(session.toJson());
      expect(restored.amountMinor, 52000);
      expect(restored.currency, 'usd');
      final legacy = WhopCheckout.fromStoredJson({
        'account_id': 'biz_test',
        'checkout_session_id': 'ch_test',
      });
      expect(legacy.hasPricing, isFalse);
    });
  });

  testCheckout('unsubmitted attempt saved without pricing starts fresh', (
    tester,
  ) async {
    await store.write(
      5,
      const WhopAttempt(
        checkout: WhopCheckout(
          accountId: 'biz_old',
          checkoutSessionId: 'ch_old',
        ),
      ),
    );
    await controller.initialize();
    await tester.pump();
    verify(() => repo.createWhopCheckout(bookingId: 5)).called(1);
    expect(controller.checkout!.amountMinor, 52000);
    expect(controller.phase, WhopCheckoutPhase.cardEntry);
  });

  test('only boolean confirmed authorizes success', () {
    for (final data in [
      {'status': 'succeeded'},
      {'confirmed': 'true'},
      {'confirmed': 1},
      {'confirmed': false},
      <String, dynamic>{},
    ]) {
      expect(WhopPaymentResult.fromJson({'data': data}).confirmed, isFalse);
    }
    expect(
      WhopPaymentResult.fromJson({
        'data': {'confirmed': true},
      }).confirmed,
      isTrue,
    );
    expect(
      WhopPaymentResult.fromJson({'status': 'unknown'}).isTerminalFailure,
      isFalse,
    );
  });

  testCheckout('confirmation success is ignored until status confirms', (
    tester,
  ) async {
    addTearDown(() => controller.setActive(false));
    when(
      () => repo.confirmWhopPayment(
        checkoutId: 'ch_test',
        confirmationToken: 'ctok_test',
      ),
    ).thenAnswer(
      (_) async => const Right(
        WhopPaymentResult(paymentId: 'pay_test', confirmed: true),
      ),
    );
    await controller.initialize();
    await controller.confirm('ctok_test');
    await tester.pump();
    expect(controller.phase, WhopCheckoutPhase.polling);
    when(
      () => repo.getWhopPaymentStatus(
        checkoutId: 'ch_test',
        paymentId: 'pay_test',
      ),
    ).thenAnswer((_) async => const Right(WhopPaymentResult(confirmed: true)));
    await tester.pump(const Duration(seconds: 3));
    expect(controller.phase, WhopCheckoutPhase.confirmed);
  });

  testCheckout('duplicate taps submit once and persist marker before request', (
    tester,
  ) async {
    addTearDown(() => controller.setActive(false));
    final response = Completer<Either<AppException, WhopPaymentResult>>();
    when(
      () => repo.confirmWhopPayment(
        checkoutId: 'ch_test',
        confirmationToken: 'ctok_test',
      ),
    ).thenAnswer((_) {
      expectSync(store.read(5)!.submitted, isTrue);
      return response.future;
    });
    await controller.initialize();
    final first = controller.confirm('ctok_test');
    await tester.pump();
    await controller.confirm('ctok_test');
    response.complete(const Right(WhopPaymentResult(paymentId: 'pay_test')));
    await first;
    verify(
      () => repo.confirmWhopPayment(
        checkoutId: 'ch_test',
        confirmationToken: 'ctok_test',
      ),
    ).called(1);
    expect(store.read(5)!.paymentId, 'pay_test');
  });

  testCheckout(
    'lost confirmation response stays unresolved and blocks another charge',
    (tester) async {
      addTearDown(() => controller.setActive(false));
      when(
        () => repo.confirmWhopPayment(
          checkoutId: 'ch_test',
          confirmationToken: 'ctok_test',
        ),
      ).thenAnswer((_) async => const Left(NoInternetException()));
      await controller.initialize();
      await controller.confirm('ctok_test');
      expect(controller.phase, WhopCheckoutPhase.pending);
      expect(controller.canCheckStatus, isFalse);
      await controller.confirm('ctok_again');
      final restored = WhopCheckoutNotifier(
        bookingId: 5,
        repository: repo,
        store: store,
      );
      addTearDown(restored.dispose);
      await restored.initialize();
      expect(restored.phase, WhopCheckoutPhase.pending);
      verify(() => repo.createWhopCheckout(bookingId: 5)).called(1);
      verifyNever(
        () => repo.confirmWhopPayment(
          checkoutId: 'ch_test',
          confirmationToken: 'ctok_again',
        ),
      );
    },
  );

  testCheckout('reopening with payment ID checks existing payment only', (
    tester,
  ) async {
    addTearDown(() => controller.setActive(false));
    await store.write(
      5,
      const WhopAttempt(
        checkout: session,
        submitted: true,
        paymentId: 'pay_test',
      ),
    );
    await controller.initialize();
    await tester.pump();
    expect(controller.phase, WhopCheckoutPhase.polling);
    verifyNever(() => repo.createWhopCheckout(bookingId: 5));
    verify(
      () => repo.getWhopPaymentStatus(
        checkoutId: 'ch_test',
        paymentId: 'pay_test',
      ),
    ).called(1);
  });

  testCheckout('poll timeout is pending; status retry does not confirm again', (
    tester,
  ) async {
    addTearDown(() => controller.setActive(false));
    await controller.initialize();
    await controller.confirm('ctok_test');
    await tester.pump(const Duration(seconds: 12));
    expect(controller.phase, WhopCheckoutPhase.pending);
    controller.checkStatus();
    await tester.pump();
    expect(controller.phase, WhopCheckoutPhase.polling);
    verify(
      () => repo.confirmWhopPayment(
        checkoutId: 'ch_test',
        confirmationToken: 'ctok_test',
      ),
    ).called(1);
  });

  testCheckout('false status remains pending and keeps polling', (
    tester,
  ) async {
    when(
      () => repo.getWhopPaymentStatus(
        checkoutId: 'ch_test',
        paymentId: 'pay_test',
      ),
    ).thenAnswer((_) async => const Right(WhopPaymentResult(confirmed: false)));
    await controller.initialize();
    await controller.confirm('ctok_test');
    await tester.pump();
    expect(controller.phase, WhopCheckoutPhase.polling);
    await tester.pump(const Duration(seconds: 3));
    verify(
      () => repo.getWhopPaymentStatus(
        checkoutId: 'ch_test',
        paymentId: 'pay_test',
      ),
    ).called(2);
  });

  testCheckout('authentication completion still requires backend status', (
    tester,
  ) async {
    addTearDown(() => controller.setActive(false));
    when(
      () => repo.confirmWhopPayment(
        checkoutId: 'ch_test',
        confirmationToken: 'ctok_test',
      ),
    ).thenAnswer(
      (_) async => const Right(
        WhopPaymentResult(
          paymentId: 'pay_test',
          status: 'requires_action',
          clientSecret: 'secret',
        ),
      ),
    );
    await controller.initialize();
    await controller.confirm('ctok_test');
    expect(controller.phase, WhopCheckoutPhase.authenticating);
    expect(controller.clientSecret, 'secret');
    controller.authenticationFinished();
    await tester.pump();
    expect(controller.phase, WhopCheckoutPhase.polling);
    expect(controller.clientSecret, isNull);
    expect(
      store.preferences
          .getKeys()
          .map((key) => store.preferences.getString(key))
          .join(),
      isNot(contains('secret')),
    );
  });

  testCheckout('pause cancels polling and late response cannot confirm', (
    tester,
  ) async {
    addTearDown(() => controller.setActive(false));
    final pending = Completer<Either<AppException, WhopPaymentResult>>();
    when(
      () => repo.getWhopPaymentStatus(
        checkoutId: 'ch_test',
        paymentId: 'pay_test',
      ),
    ).thenAnswer((_) => pending.future);
    await controller.initialize();
    await controller.confirm('ctok_test');
    controller.setActive(false);
    pending.complete(const Right(WhopPaymentResult(confirmed: true)));
    await tester.pump();
    expect(controller.phase, isNot(WhopCheckoutPhase.confirmed));
    controller.setActive(true);
    await tester.pump();
    expect(controller.phase, WhopCheckoutPhase.confirmed);
  });

  testCheckout(
    'slow status requests never overlap even across manual restart',
    (tester) async {
      addTearDown(() => controller.setActive(false));
      final pending = Completer<Either<AppException, WhopPaymentResult>>();
      when(
        () => repo.getWhopPaymentStatus(
          checkoutId: 'ch_test',
          paymentId: 'pay_test',
        ),
      ).thenAnswer((_) => pending.future);
      await controller.initialize();
      await controller.confirm('ctok_test');
      controller.checkStatus();
      await tester.pump(const Duration(seconds: 6));
      verify(
        () => repo.getWhopPaymentStatus(
          checkoutId: 'ch_test',
          paymentId: 'pay_test',
        ),
      ).called(1);
      pending.complete(const Right(WhopPaymentResult()));
      await tester.pump();
    },
  );

  test('recovery is isolated by user and environment', () async {
    await store.write(5, const WhopAttempt(checkout: session, submitted: true));
    expect(WhopAttemptStore(store.preferences, 'dev:user2').read(5), isNull);
    expect(WhopAttemptStore(store.preferences, 'prod:user1').read(5), isNull);
  });
}
