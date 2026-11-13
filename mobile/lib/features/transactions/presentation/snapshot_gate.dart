import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:cuzdan_kocu/core/widgets/state_views.dart';
import 'package:cuzdan_kocu/features/transactions/application/transaction_rules.dart';
import 'package:cuzdan_kocu/features/transactions/application/transactions_controller.dart';

/// Shows the loaded snapshot, or a loading block, or an error with retry. Data kept
/// during a refresh stays on screen.
class SnapshotGate extends StatelessWidget {
  const SnapshotGate({
    super.key,
    required this.state,
    required this.onRetry,
    required this.builder,
  });

  final AsyncValue<TransactionsSnapshot> state;
  final VoidCallback onRetry;
  final Widget Function(TransactionsSnapshot snapshot) builder;

  @override
  Widget build(BuildContext context) {
    final snapshot = visibleSnapshot(state);
    if (snapshot != null) return builder(snapshot);
    final error = state.error;
    if (error != null) {
      return ErrorState(
        message: transactionErrorText(
          error,
          'İşlemler yüklenemedi, biraz sonra tekrar dener misin?',
        ),
        onRetry: onRetry,
      );
    }
    return const LoadingBlock();
  }
}
