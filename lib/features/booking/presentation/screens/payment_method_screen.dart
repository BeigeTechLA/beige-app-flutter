import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../../app/route_names.dart';

/// Compatibility entry point: card details are collected only after submission.
class PaymentMethodScreen extends StatelessWidget {
  const PaymentMethodScreen({super.key, required this.bookingId});
  final int bookingId;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Payment method')),
    body: SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Text(
              'Enter your card securely with Whop after reviewing your booking.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: () => context.goNamed(
                RouteNames.reviewConfirm,
                pathParameters: {'bookingId': bookingId.toString()},
              ),
              child: const Text('Review booking'),
            ),
          ],
        ),
      ),
    ),
  );
}
