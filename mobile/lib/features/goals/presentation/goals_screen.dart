import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:cuzdan_kocu/core/models/finance_models.dart';
import 'package:cuzdan_kocu/core/theme/app_palette.dart';
import 'package:cuzdan_kocu/core/widgets/app_page_scaffold.dart';
import 'package:cuzdan_kocu/core/widgets/feedback.dart';
import 'package:cuzdan_kocu/features/goals/application/goal_milestones.dart';
import 'package:cuzdan_kocu/features/goals/application/saving_goals_providers.dart';
import 'package:cuzdan_kocu/features/goals/presentation/envelopes_tab.dart';
import 'package:cuzdan_kocu/features/goals/presentation/goal_create_sheet.dart';
import 'package:cuzdan_kocu/features/goals/presentation/goal_detail_page.dart';
import 'package:cuzdan_kocu/features/goals/presentation/goal_format.dart';
import 'package:cuzdan_kocu/features/goals/presentation/goal_list_view.dart';
import 'package:cuzdan_kocu/features/goals/presentation/goal_surface_switch.dart';

/// Hedefler + Zarflar. Query parameters come from the web routes:
/// `sekme` (`zarflar` or `hedefler`), `hedef` (goal id) and `zarf` (envelope slug).
class GoalsScreen extends ConsumerStatefulWidget {
  const GoalsScreen({
    super.key,
    this.initialTab,
    this.selectedGoalId,
    this.selectedEnvelopeSlug,
  });

  final String? initialTab;
  final String? selectedGoalId;
  final String? selectedEnvelopeSlug;

  @override
  ConsumerState<GoalsScreen> createState() => _GoalsScreenState();
}

class _GoalsScreenState extends ConsumerState<GoalsScreen> {
  late GoalSurface _surface;
  String? _pendingGoalId;

  /// Last progress percentage per goal, so each milestone is announced once.
  final Map<String, double> _milestoneProgress = <String, double>{};

  @override
  void initState() {
    super.initState();
    _surface = _surfaceFor(widget.initialTab, widget.selectedEnvelopeSlug);
    _pendingGoalId = widget.selectedGoalId;
  }

  @override
  void didUpdateWidget(GoalsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialTab != widget.initialTab ||
        oldWidget.selectedEnvelopeSlug != widget.selectedEnvelopeSlug) {
      _surface = _surfaceFor(widget.initialTab, widget.selectedEnvelopeSlug);
    }
    if (oldWidget.selectedGoalId != widget.selectedGoalId) {
      _pendingGoalId = widget.selectedGoalId;
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<AsyncValue<List<SavingGoalProgress>>>(
      savingGoalsProvider,
      (previous, next) => _announceMilestones(next.value),
    );
    _openRequestedGoal(ref.watch(savingGoalsProvider).value);

    final palette = context.palette;
    final onGoals = _surface == GoalSurface.goals;
    return AppPageScaffold(
      title: onGoals ? 'Hedefler' : 'Zarflar',
      floatingActionButton: onGoals
          ? FloatingActionButton.extended(
              onPressed: () => _openCreate(GoalMode.accumulation),
              backgroundColor: palette.primary,
              foregroundColor: palette.primaryForeground,
              icon: const Icon(Icons.add),
              label: const Text('Hedef oluştur'),
            )
          : null,
      // The envelope tab scrolls on its own, so it gets the height left under the switch.
      body: Column(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: GoalSurfaceSwitch(value: _surface, onChanged: _selectSurface),
          ),
          Expanded(
            child: onGoals
                ? GoalsListBody(
                    onCreate: () => _openCreate(GoalMode.accumulation),
                    onOpenGoal: _openGoal,
                  )
                : EnvelopesTab(selectedSlug: widget.selectedEnvelopeSlug),
          ),
        ],
      ),
    );
  }

  /// The segment lives in the URL, as on the web, so a tab reset to `/goals` resets it too.
  void _selectSurface(GoalSurface next) {
    setState(() => _surface = next);
    context.go(next == GoalSurface.goals ? '/goals' : '/goals?sekme=zarflar');
  }

  Future<void> _openCreate(GoalMode mode) async {
    final message = await showGoalCreateSheet(context, initialMode: mode);
    if (!mounted || message == null) return;
    showAppMessage(context, message);
  }

  Future<void> _openGoal(String goalId) async {
    final message = await Navigator.of(context, rootNavigator: true).push<String>(
      MaterialPageRoute<String>(builder: (_) => GoalDetailPage(goalId: goalId)),
    );
    if (!mounted || message == null) return;
    showAppMessage(context, message);
  }

  /// Opens the goal named by `?hedef=` once the list has loaded and contains it.
  /// Like the web, the request only applies to the goals surface.
  void _openRequestedGoal(List<SavingGoalProgress>? items) {
    final goalId = _pendingGoalId;
    if (goalId == null || items == null) return;
    _pendingGoalId = null;
    if (_surface != GoalSurface.goals || !items.any((item) => item.goal.id == goalId)) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_openGoal(goalId));
    });
  }

  /// Toasts the highest milestone each goal crossed since the previous load.
  void _announceMilestones(List<SavingGoalProgress>? items) {
    if (items == null || !mounted) return;
    final latest = <String, double>{};
    for (final item in items) {
      final percent = goalProgressPercent(item.progressPercent);
      latest[item.goal.id] = percent;
      final previous = _milestoneProgress[item.goal.id];
      if (previous == null) continue;
      final milestone = crossedMilestone(previous: previous, current: percent);
      if (milestone != null) {
        showAppMessage(context, '${item.goal.title}: ${milestone.message}');
      }
    }
    _milestoneProgress
      ..clear()
      ..addAll(latest);
  }
}

GoalSurface _surfaceFor(String? tab, String? envelopeSlug) =>
    envelopeSlug != null || tab == 'zarflar' ? GoalSurface.envelopes : GoalSurface.goals;
