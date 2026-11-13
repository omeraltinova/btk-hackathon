import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:cuzdan_kocu/core/models/finance_models.dart';
import 'package:cuzdan_kocu/core/widgets/feedback.dart';
import 'package:cuzdan_kocu/features/transactions/application/transaction_rules.dart';
import 'package:cuzdan_kocu/features/transactions/application/transactions_controller.dart';
import 'package:cuzdan_kocu/features/transactions/presentation/transaction_edit_sheet.dart';

/// Pull-to-refresh: materializes due recurring rules, then reloads every list.
Future<void> refreshTransactions(BuildContext context, WidgetRef ref) async {
  try {
    await ref.read(transactionsControllerProvider.notifier).refresh();
  } on Exception catch (error) {
    if (context.mounted) {
      showAppMessage(
        context,
        transactionErrorText(error, 'İşlemler yenilenemedi, tekrar dener misin?'),
        isError: true,
      );
    }
  }
}

void openTransactionEditor(BuildContext context, Transaction transaction) =>
    unawaited(showTransactionEditSheet(context, transaction: transaction));

Future<void> toggleSubscriptionActive(
  BuildContext context,
  WidgetRef ref,
  Subscription subscription,
) async {
  try {
    await ref.read(transactionsControllerProvider.notifier).toggleSubscription(subscription);
  } on Exception catch (error) {
    if (context.mounted) {
      showAppMessage(
        context,
        transactionErrorText(error, 'Durum güncellenemedi, tekrar dener misin?'),
        isError: true,
      );
    }
  }
}

/// Deletes the recurring rule after confirmation. Past transactions are kept.
Future<void> confirmDeleteSubscription(
  BuildContext context,
  WidgetRef ref,
  Subscription subscription,
) async {
  final confirmed = await showConfirmDialog(
    context,
    title: 'Tekrarlayan kaydı sil',
    message: 'Bu tekrarlayan kayıt silinsin mi? Geçmiş işlem kayıtları silinmez.',
    confirmLabel: 'Sil',
    destructive: true,
  );
  if (!confirmed || !context.mounted) return;
  try {
    await ref.read(transactionsControllerProvider.notifier).deleteSubscription(subscription.id);
  } on Exception catch (error) {
    if (context.mounted) {
      showAppMessage(
        context,
        transactionErrorText(error, 'Tekrarlayan kayıt silinemedi, tekrar dener misin?'),
        isError: true,
      );
    }
  }
}
