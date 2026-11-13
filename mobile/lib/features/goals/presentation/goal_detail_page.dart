import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:cuzdan_kocu/core/format/money.dart';
import 'package:cuzdan_kocu/core/handoff/chat_handoff.dart';
import 'package:cuzdan_kocu/core/models/finance_models.dart';
import 'package:cuzdan_kocu/core/widgets/app_page_scaffold.dart';
import 'package:cuzdan_kocu/core/widgets/feedback.dart';
import 'package:cuzdan_kocu/core/widgets/state_views.dart';
import 'package:cuzdan_kocu/features/goals/application/goal_coach_plan.dart';
import 'package:cuzdan_kocu/features/goals/application/goal_form_rules.dart';
import 'package:cuzdan_kocu/features/goals/application/saving_goals_providers.dart';
import 'package:cuzdan_kocu/features/goals/presentation/goal_detail_panels.dart';
import 'package:cuzdan_kocu/features/goals/presentation/goal_format.dart';
import 'package:cuzdan_kocu/features/goals/presentation/goal_related_spending.dart';
import 'package:cuzdan_kocu/features/goals/presentation/goal_stats_panel.dart';
import 'package:cuzdan_kocu/features/goals/presentation/goal_widgets.dart';

const String _contributionHint = 'Katkı tutarını 1250,50 biçiminde girer misin?';

/// Full page for one goal. Deleting it pops the page with the confirmation message,
/// so the goal list can show it once the route is gone.
class GoalDetailPage extends ConsumerStatefulWidget {
  const GoalDetailPage({super.key, required this.goalId});

  final String goalId;

  @override
  ConsumerState<GoalDetailPage> createState() => _GoalDetailPageState();
}

class _GoalDetailPageState extends ConsumerState<GoalDetailPage> {
  bool _busy = false;
  String? _error;

  @override
  Widget build(BuildContext context) {
    final goals = ref.watch(savingGoalsProvider);
    final entry = _findEntry(goals.value, widget.goalId);
    return AppPageScaffold(
      title: 'Hedef detayı',
      body: entry == null ? _missingState(goals) : _content(entry),
    );
  }

  Widget _missingState(AsyncValue<List<SavingGoalProgress>> goals) {
    final error = goals.error;
    if (error != null) {
      return ErrorState(
        message: goalErrorText(error, 'Akıllı hedefler yüklenemedi.'),
        onRetry: () => ref.invalidate(savingGoalsProvider),
      );
    }
    if (goals.isLoading) return const LoadingBlock();
    return const Center(
      child: EmptyState(icon: Icons.flag_outlined, title: 'Hedef bulunamadı.'),
    );
  }

  Widget _content(SavingGoalProgress entry) {
    final goal = entry.goal;
    final error = _error;
    final categoryId = goal.categoryId;
    return RefreshIndicator(
      onRefresh: () => reloadSavingGoals(ref),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: <Widget>[
          GoalHeaderPanel(goal: goal, progress: entry),
          const SizedBox(height: 16),
          GoalActionsPanel(
            goal: goal,
            busy: _busy,
            onStatus: (status) => _setStatus(goal, status),
            onContribute: (amount) => _contribute(goal, amount),
            onCoach: () => _askCoach(goal),
            onDelete: () => _delete(goal),
          ),
          if (error != null) ...<Widget>[
            const SizedBox(height: 12),
            GoalErrorBanner(message: error),
          ],
          const SizedBox(height: 16),
          GoalStatsPanel(goal: goal, progress: entry),
          if (goal.isExpenseReduction && categoryId != null) ...<Widget>[
            const SizedBox(height: 16),
            GoalRelatedSpending(goal: goal, categoryId: categoryId),
          ],
        ],
      ),
    );
  }

  Future<bool> _setStatus(SavingGoal goal, String status) => _run(
    () => ref.read(savingGoalActionsProvider).setStatus(goal.id, status),
    success: _statusSuccess(status),
    fallback: 'Hedef güncellenemedi.',
  );

  Future<bool> _contribute(SavingGoal goal, String raw) async {
    final kurus = parseGoalAmount(raw);
    if (kurus == null || kurus <= 0) {
      setState(() => _error = _contributionHint);
      return false;
    }
    return _run(
      () => ref.read(savingGoalActionsProvider).addContribution(goal.id, Money.toApi(kurus)),
      success: 'Katkı hedefe eklendi.',
      fallback: 'Hedef güncellenemedi.',
    );
  }

  /// Runs one write with the busy flag set, an inline error on failure and a toast on success.
  Future<bool> _run(
    Future<Object?> Function() write, {
    required String success,
    required String fallback,
  }) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await write();
      if (mounted) showAppMessage(context, success);
      return true;
    } on Object catch (error) {
      if (mounted) setState(() => _error = goalErrorText(error, fallback));
      return false;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _delete(SavingGoal goal) async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Hedefi sil',
      message: 'Bu hedefi silmek istediğine emin misin?',
      confirmLabel: 'Sil',
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(savingGoalActionsProvider).delete(goal.id);
      if (mounted) Navigator.of(context).pop('Hedef silindi.');
    } on Object catch (error) {
      if (mounted) setState(() => _error = goalErrorText(error, 'Hedef silinemedi.'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Queues the planning request, closes this page, then opens the chat tab. The page
  /// must be popped first, or the pushed route would stay on top of the chat.
  void _askCoach(SavingGoal goal) {
    final router = GoRouter.of(context);
    ref.read(pendingChatMessageProvider.notifier).queue(coachPlanMessage(goal));
    Navigator.of(context).pop();
    router.go('/chat');
  }
}

SavingGoalProgress? _findEntry(List<SavingGoalProgress>? items, String goalId) {
  if (items == null) return null;
  for (final item in items) {
    if (item.goal.id == goalId) return item;
  }
  return null;
}

String _statusSuccess(String status) => switch (status) {
  'active' => 'Hedef yeniden aktif.',
  'paused' => 'Hedef duraklatıldı.',
  _ => 'Hedef tamamlandı.',
};
