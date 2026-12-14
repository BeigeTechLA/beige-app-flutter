import 'package:beige/config/env.dart';
import 'package:beige/features/booking/presentation/screens/whop_checkout_screen.dart';
import 'package:beige/features/payment/data/whop_attempt_store.dart';
import 'package:beige/features/payment/domain/entities/whop_checkout.dart';
import 'package:beige/features/payment/domain/entities/whop_payment_result.dart';
import 'package:beige/features/payment/domain/repositories/payment_repository.dart';
import 'package:beige/features/payment/presentation/providers/payment_providers.dart';
import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

class MockPaymentRepository extends Mock implements PaymentRepository {}

void main() {
  const session = WhopCheckout(
    accountId: 'biz_test',
    checkoutSessionId: 'ch_test',
  );
  late WhopAttemptStore store;
  late MockPaymentRepository repo;
  setUp(() async {
    Env.init(Environment.dev);
    SharedPreferences.setMockInitialValues({});
    store = WhopAttemptStore(
      await SharedPreferences.getInstance(),
      'dev:user1',
    );
    repo = MockPaymentRepository();
    when(
      () => repo.getWhopPaymentStatus(
        checkoutId: 'ch_test',
        paymentId: 'pay_test',
      ),
    ).thenAnswer((_) async => const Right(WhopPaymentResult()));
  });

  Future<void> open(WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          whopAttemptStoreProvider.overrideWithValue(store),
          paymentRepositoryProvider.overrideWithValue(repo),
        ],
        child: const MaterialApp(
          home: WhopCheckoutScreen(
            bookingId: 5,
            fullName: 'Test buyer',
            email: 'buyer@example.com',
            phone: '1234567890',
          ),
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets(
    'unknown confirmation shows support guidance without a Pay button',
    (tester) async {
      await store.write(
        5,
        const WhopAttempt(checkout: session, submitted: true),
      );
      await open(tester);
      expect(find.textContaining('before paying again'), findsOneWidget);
      expect(find.text('Check status'), findsNothing);
      verifyNever(() => repo.createWhopCheckout(bookingId: 5));
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('pending timeout offers status retry and never another charge', (
    tester,
  ) async {
    await store.write(
      5,
      const WhopAttempt(
        checkout: session,
        submitted: true,
        paymentId: 'pay_test',
      ),
    );
    await open(tester);
    await tester.pump(const Duration(minutes: 2));
    expect(find.text('Check status'), findsOneWidget);
    await tester.tap(find.text('Check status'));
    await tester.pump();
    expect(find.text('Confirming your payment…'), findsOneWidget);
    verifyNever(() => repo.createWhopCheckout(bookingId: 5));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('explicit failure stays on checkout with safe guidance', (
    tester,
  ) async {
    await store.write(
      5,
      const WhopAttempt(
        checkout: session,
        submitted: true,
        paymentId: 'pay_test',
      ),
    );
    when(
      () => repo.getWhopPaymentStatus(
        checkoutId: 'ch_test',
        paymentId: 'pay_test',
      ),
    ).thenAnswer((_) async => const Right(WhopPaymentResult(status: 'failed')));
    await open(tester);
    expect(find.textContaining('Payment was not completed'), findsOneWidget);
    expect(find.text('Check status'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('production cannot submit sandbox payments', (tester) async {
    Env.init(Environment.prod);
    await open(tester);
    expect(
      find.textContaining('Checkout is not available yet'),
      findsOneWidget,
    );
    verifyNever(() => repo.createWhopCheckout(bookingId: 5));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('confirmed backend status returns confirmed to caller once', (
    tester,
  ) async {
    await store.write(
      5,
      const WhopAttempt(
        checkout: session,
        submitted: true,
        paymentId: 'pay_test',
      ),
    );
    when(
      () => repo.getWhopPaymentStatus(
        checkoutId: 'ch_test',
        paymentId: 'pay_test',
      ),
    ).thenAnswer((_) async => const Right(WhopPaymentResult(confirmed: true)));
    WhopCheckoutResult? result;
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (context, _) => Scaffold(
            body: TextButton(
              onPressed: () async {
                result = await context.push<WhopCheckoutResult>('/checkout');
              },
              child: const Text('Open checkout'),
            ),
          ),
        ),
        GoRoute(
          path: '/checkout',
          builder: (_, _) => const WhopCheckoutScreen(
            bookingId: 5,
            fullName: 'Test',
            email: 'buyer@example.com',
            phone: '1234567890',
          ),
        ),
      ],
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          whopAttemptStoreProvider.overrideWithValue(store),
          paymentRepositoryProvider.overrideWithValue(repo),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.tap(find.text('Open checkout'));
    await tester.pumpAndSettle();
    expect(result, WhopCheckoutResult.confirmed);
    expect(find.text('Open checkout'), findsOneWidget);
    verify(
      () => repo.getWhopPaymentStatus(
        checkoutId: 'ch_test',
        paymentId: 'pay_test',
      ),
    ).called(1);
    await tester.pumpWidget(const SizedBox());
    router.dispose();
  });
}
