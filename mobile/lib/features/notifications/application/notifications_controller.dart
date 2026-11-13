import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:cuzdan_kocu/core/auth/auth_controller.dart';
import 'package:cuzdan_kocu/core/models/misc_models.dart';
import 'package:cuzdan_kocu/features/notifications/data/insights_repository.dart';

/// How long a dismissal can be undone before it is sent to the server (web: 5 s).
const Duration insightUndoWindow = Duration(seconds: 5);

/// Active coach insights for the visible profile. Dismissals are optimistic: the card
/// disappears at once and the PATCH is sent after [insightUndoWindow] unless undone.
class NotificationsController extends AsyncNotifier<List<ProactiveInsight>> {
  final Map<String, _PendingDismissal> _pending = <String, _PendingDismissal>{};

  @override
  Future<List<ProactiveInsight>> build() async {
    final scope = ref.watch(activeScopeProvider);
    _pending.removeWhere((_, pending) {
      if (pending.scope == scope) return false;
      pending.timer.cancel();
      return true;
    });
    final rows = await InsightsRepository(ref.read(apiClientProvider)).list();
    return rows
        .where((insight) => !insight.isDismissed && !_pending.containsKey(insight.id))
        .toList(growable: false);
  }

  /// Hides [insight] now. [onFailed] runs if the server rejects the dismissal later.
  void dismiss(ProactiveInsight insight, {required void Function() onFailed}) {
    final current = state.value;
    if (current == null || _pending.containsKey(insight.id)) return;
    state = AsyncData(current.where((item) => item.id != insight.id).toList(growable: false));
    _pending[insight.id] = _PendingDismissal(
      insight: insight,
      scope: ref.read(activeScopeProvider),
      timer: Timer(insightUndoWindow, () => unawaited(_commit(insight.id, onFailed))),
    );
  }

  /// Cancels a pending dismissal and puts the insight back at the top of the list.
  void undoDismiss(String insightId) {
    final pending = _pending.remove(insightId);
    if (pending == null) return;
    pending.timer.cancel();
    _restore(pending.insight);
  }

  Future<void> _commit(String insightId, void Function() onFailed) async {
    final pending = _pending.remove(insightId);
    if (pending == null || !ref.mounted) return;
    if (pending.scope != ref.read(activeScopeProvider)) return;
    try {
      await InsightsRepository(ref.read(apiClientProvider)).dismiss(insightId);
    } on Object {
      if (!ref.mounted) return;
      _restore(pending.insight);
      onFailed();
    }
  }

  void _restore(ProactiveInsight insight) {
    final current = state.value ?? const <ProactiveInsight>[];
    if (current.any((item) => item.id == insight.id)) return;
    state = AsyncData(<ProactiveInsight>[insight, ...current]);
  }
}

class _PendingDismissal {
  const _PendingDismissal({required this.insight, required this.scope, required this.timer});

  final ProactiveInsight insight;
  final String? scope;
  final Timer timer;
}

final notificationsProvider =
    AsyncNotifierProvider<NotificationsController, List<ProactiveInsight>>(
      NotificationsController.new,
    );
