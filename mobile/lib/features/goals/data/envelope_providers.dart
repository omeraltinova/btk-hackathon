import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:cuzdan_kocu/core/auth/auth_controller.dart';
import 'package:cuzdan_kocu/core/models/finance_models.dart';
import 'package:cuzdan_kocu/features/goals/data/envelope_repository.dart';

/// Month summary behind the Zarflar tab. Watches [activeScopeProvider] so the
/// list refetches when a parent switches into a child profile (or back).
final envelopeSummaryProvider = FutureProvider.autoDispose<TransactionSummary>((ref) {
  ref.watch(activeScopeProvider);
  return ref.watch(envelopeRepositoryProvider).summary();
});
