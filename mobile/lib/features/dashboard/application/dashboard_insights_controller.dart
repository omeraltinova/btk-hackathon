import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:cuzdan_kocu/core/api/api_exception.dart';
import 'package:cuzdan_kocu/core/auth/auth_controller.dart';
import 'package:cuzdan_kocu/core/models/misc_models.dart';
import 'package:cuzdan_kocu/features/dashboard/application/dashboard_calculations.dart';
import 'package:cuzdan_kocu/features/dashboard/application/dashboard_providers.dart';
import 'package:cuzdan_kocu/features/dashboard/data/dashboard_api.dart';

class _PendingDismissal {
  const _PendingDismissal(this.insight, this.timer);

  final ProactiveInsight insight;
  final Timer timer;
}

/// Coach notes on the overview. Dismissing hides a note at once; the server call
/// waits out the undo window, so "Geri al" can bring it back (web: 5 s toast).
class DashboardInsightsController extends AsyncNotifier<List<ProactiveInsight>> {
  final Map<String, _PendingDismissal> _pending = <String, _PendingDismissal>{};
  bool _alive = false;

  @override
  Future<List<ProactiveInsight>> build() async {
    ref.watch(activeScopeProvider);
    _alive = true;
    ref.onDispose(_dispose);
    await ref.watch(dashboardMaterializeProvider.future);
    return ref.read(dashboardApiProvider).insights();
  }

  /// Hides [insight] now and sends the dismiss call after the undo window.
  /// [onFailure] gets a Turkish message if the server call fails; the note comes back.
  void dismiss(ProactiveInsight insight, {required void Function(String message) onFailure}) {
    final current = state.value;
    if (current == null || _pending.containsKey(insight.id)) return;
    state = AsyncData(
      current.where((item) => item.id != insight.id).toList(growable: false),
    );
    final timer = Timer(dashboardInsightUndoWindow, () {
      unawaited(_commit(insight, onFailure));
    });
    _pending[insight.id] = _PendingDismissal(insight, timer);
  }

  /// Brings back a note dismissed within the undo window. No-op otherwise.
  void undo(String insightId) {
    final pending = _pending.remove(insightId);
    if (pending == null) return;
    pending.timer.cancel();
    _restore(pending.insight);
  }

  /// Re-scans the notes on the server (`POST /api/insights/refresh`).
  Future<void> refresh() async {
    final next = await ref.read(dashboardApiProvider).refreshInsights();
    if (!_alive) return;
    state = AsyncData(
      next.where((item) => !_pending.containsKey(item.id)).toList(growable: false),
    );
  }

  Future<void> _commit(ProactiveInsight insight, void Function(String message) onFailure) async {
    if (_pending.remove(insight.id) == null) return;
    try {
      await ref.read(dashboardApiProvider).dismissInsight(insight.id);
    } on ApiException catch (error) {
      _restore(insight);
      onFailure(error.message);
    }
  }

  void _restore(ProactiveInsight insight) {
    final current = state.value;
    if (!_alive || current == null) return;
    if (current.any((item) => item.id == insight.id)) return;
    state = AsyncData(<ProactiveInsight>[insight, ...current]);
  }

  void _dispose() {
    _alive = false;
    for (final pending in _pending.values) {
      pending.timer.cancel();
    }
    _pending.clear();
  }
}

final dashboardInsightsProvider =
    AsyncNotifierProvider<DashboardInsightsController, List<ProactiveInsight>>(
      DashboardInsightsController.new,
    );
