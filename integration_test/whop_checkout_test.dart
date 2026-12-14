// Native WebView contract tests. The Whop SDK and backend are simulated:
// these do not charge cards or claim to validate live Whop sandbox behavior.
import 'package:beige/config/env.dart';
import 'package:beige/features/booking/presentation/screens/whop_checkout_screen.dart';
import 'package:beige/features/payment/data/whop_attempt_store.dart';
import 'package:beige/features/payment/domain/entities/whop_checkout.dart';
import 'package:beige/features/payment/domain/entities/whop_payment_result.dart';
import 'package:beige/features/payment/domain/repositories/payment_repository.dart';
import 'package:beige/features/payment/presentation/providers/payment_providers.dart';
import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:integration_test/integration_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Repository extends Mock implements PaymentRepository {}

class _CheckoutAssets extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) => rootBundle.load(key);

  @override
  Future<String> loadString(String key, {bool cache = true}) async {
    final source = await rootBundle.loadString(key);
    if (key != 'assets/payment/whop_checkout.html') return source;
    return source.replaceFirst(
      RegExp(r'<script src="https://cdn.whop.com/[^>]+></script>'),
      '''<script>
      window.WhopElements = () => ({ payments: {
        create: () => ({
          create: (kind, callbacks = {}) => ({ mount: () => {
            if (kind === 'card') setTimeout(() => {
              callbacks.onReady();
              callbacks.onChange({complete: true});
              document.getElementById('pay').click();
              document.getElementById('pay').click();
            }, 300);
          }}),
          createConfirmationToken: async () => ({confirmationToken: 'ctok_fixture'})
        }),
        handleNextAction: async () => ({status: 'succeeded'})
      }});
      </script>''',
    );
  }
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  for (final outcome in ['confirmed', 'failed', 'authentication']) {
    testWidgets('native card bridge → $outcome', (tester) async {
      Env.init(Environment.dev);
      SharedPreferences.setMockInitialValues({});
      final store = WhopAttemptStore(
        await SharedPreferences.getInstance(),
        'fixture:$outcome',
      );
      final repository = _Repository();
      var statusCalls = 0;
      when(() => repository.createWhopCheckout(bookingId: 5)).thenAnswer(
        (_) async => const Right(
          WhopCheckout(
            accountId: 'biz_fixture',
            checkoutSessionId: 'ch_fixture',
          ),
        ),
      );
      when(
        () => repository.confirmWhopPayment(
          checkoutId: 'ch_fixture',
          confirmationToken: 'ctok_fixture',
        ),
      ).thenAnswer(
        (_) async => Right(
          WhopPaymentResult(
            paymentId: 'pay_fixture',
            status: outcome == 'authentication' ? 'requires_action' : '',
            clientSecret: outcome == 'authentication' ? 'fixture_secret' : null,
          ),
        ),
      );
      when(
        () => repository.getWhopPaymentStatus(
          checkoutId: 'ch_fixture',
          paymentId: 'pay_fixture',
        ),
      ).thenAnswer((_) async {
        statusCalls++;
        return Right(
          WhopPaymentResult(
            confirmed: outcome != 'failed' && statusCalls >= 2,
            status: outcome == 'failed' ? 'failed' : 'processing',
          ),
        );
      });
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
                child: const Text('Start checkout test'),
              ),
            ),
          ),
          GoRoute(
            path: '/checkout',
            builder: (_, _) => const WhopCheckoutScreen(
              bookingId: 5,
              fullName: 'Fixture Buyer',
              email: 'fixture@example.com',
              phone: '1234567890',
            ),
          ),
        ],
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            paymentRepositoryProvider.overrideWithValue(repository),
            whopAttemptStoreProvider.overrideWithValue(store),
          ],
          child: DefaultAssetBundle(
            bundle: _CheckoutAssets(),
            child: MaterialApp.router(routerConfig: router),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Start checkout test'));
      final deadline = DateTime.now().add(const Duration(seconds: 35));
      while (DateTime.now().isBefore(deadline)) {
        await tester.pump(const Duration(milliseconds: 200));
        if (result != null ||
            find
                .textContaining('Payment was not completed')
                .evaluate()
                .isNotEmpty)
          break;
      }
      if (outcome == 'failed') {
        expect(
          find.textContaining('Payment was not completed'),
          findsOneWidget,
        );
        expect(result, isNull);
      } else {
        expect(result, WhopCheckoutResult.confirmed);
        expect(statusCalls, 2);
      }
      verify(
        () => repository.confirmWhopPayment(
          checkoutId: 'ch_fixture',
          confirmationToken: 'ctok_fixture',
        ),
      ).called(1);
      expect(store.read(5)!.paymentId, 'pay_fixture');
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      router.dispose();
    });
  }
}
