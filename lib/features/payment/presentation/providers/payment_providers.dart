import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/providers/core_providers.dart';
import '../../../../config/env.dart';
import '../../data/whop_attempt_store.dart';
import '../../data/datasources/payment_remote_datasource.dart';
import '../../data/repositories/payment_repository_impl.dart';
import '../../domain/repositories/payment_repository.dart';

final _paymentRemoteDataSourceProvider = Provider<PaymentRemoteDataSource>((
  ref,
) {
  final dioClient = ref.watch(dioClientProvider);
  return PaymentRemoteDataSource(dioClient);
});

final paymentRepositoryProvider = Provider<PaymentRepository>((ref) {
  final dataSource = ref.watch(_paymentRemoteDataSourceProvider);
  return PaymentRepositoryImpl(dataSource);
});

final whopAttemptStoreProvider = Provider<WhopAttemptStore>((ref) {
  final prefs = ref.watch(sharedPreferencesProvider);
  final userId = prefs.getString('user_id');
  if (userId == null || userId.isEmpty) {
    throw StateError('Sign in before starting checkout');
  }
  return WhopAttemptStore(prefs, '${Env.apiUrl}:$userId');
});
