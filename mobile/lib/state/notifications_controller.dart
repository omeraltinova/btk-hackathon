import 'dart:async';

import 'package:cuzdan_kocu/models/insight_models.dart';
import 'package:cuzdan_kocu/state/auth_controller.dart';
import 'package:cuzdan_kocu/state/core_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class NotificationsState {
  const NotificationsState({
    this.insights = const <ProactiveInsightModel>[],
    this.seenIds = const <String>{},
    this.isLoading = false,
    this.error,
  });

  final List<ProactiveInsightModel> insights;
  final Set<String> seenIds;
  final bool isLoading;
  final String? error;

  int get unseenCount => insights.where((i) => !seenIds.contains(i.id)).length;

  NotificationsState copyWith({
    List<ProactiveInsightModel>? insights,
    Set<String>? seenIds,
    bool? isLoading,
    String? error,
    bool clearError = false,
  }) {
    return NotificationsState(
      insights: insights ?? this.insights,
      seenIds: seenIds ?? this.seenIds,
      isLoading: isLoading ?? this.isLoading,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

class NotificationsNotifier extends Notifier<NotificationsState> {
  final Map<String, Timer> _pendingDismissTimers = <String, Timer>{};
  final Map<String, ProactiveInsightModel> _pendingDismissItems =
      <String, ProactiveInsightModel>{};

  @override
  NotificationsState build() {
    ref.onDispose(() {
      for (final timer in _pendingDismissTimers.values) {
        timer.cancel();
      }
      _pendingDismissTimers.clear();
      _pendingDismissItems.clear();
    });

    final auth = ref.watch(authProvider);
    final seen = ref.read(localStoreProvider).readBellSeenIds();
    if (auth.isAuthenticated) {
      Future<void>.microtask(load);
    }
    return NotificationsState(seenIds: seen);
  }

  Future<void> load() async {
    if (!ref.read(authProvider).isAuthenticated) return;
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final raw = await ref.read(apiClientProvider).getJson('/api/insights');
      final items = (raw as List<dynamic>? ?? const <dynamic>[])
          .map((e) => ProactiveInsightModel.fromJson(e as Map<String, dynamic>))
          .where((i) => !i.isDismissed)
          .toList();
      state = state.copyWith(insights: items, isLoading: false);
    } catch (_) {
      state = state.copyWith(
        isLoading: false,
        error: 'Bildirimler yüklenemedi.',
      );
    }
  }

  void syncFromInsights(List<ProactiveInsightModel> items) {
    state = state.copyWith(
      insights: items.where((i) => !i.isDismissed).toList(),
    );
  }

  Future<void> markAllAsRead() async {
    final next = <String>{...state.seenIds};
    for (final insight in state.insights) {
      next.add(insight.id);
    }
    state = state.copyWith(seenIds: next);
    await ref.read(localStoreProvider).writeBellSeenIds(next);
  }

  /// Optimistically hides an insight and commits `PATCH /api/insights/{id}/dismiss`
  /// after 5 seconds unless cancelled via [undoDismiss].
  void scheduleDismiss(
    String insightId, {
    void Function(String errorMessage)? onServerError,
  }) {
    final targetIndex = state.insights.indexWhere((i) => i.id == insightId);
    if (targetIndex == -1 || _pendingDismissTimers.containsKey(insightId)) {
      return;
    }
    final target = state.insights[targetIndex];
    _pendingDismissItems[insightId] = target;
    state = state.copyWith(
      insights: state.insights.where((i) => i.id != insightId).toList(),
      clearError: true,
    );

    _pendingDismissTimers[insightId] = Timer(const Duration(seconds: 5), () {
      _pendingDismissTimers.remove(insightId);
      final removed = _pendingDismissItems.remove(insightId);
      _commitDismiss(insightId, removed, onServerError: onServerError);
    });
  }

  Future<void> _commitDismiss(
    String insightId,
    ProactiveInsightModel? backup, {
    void Function(String errorMessage)? onServerError,
  }) async {
    try {
      await ref
          .read(apiClientProvider)
          .patchJson('/api/insights/$insightId/dismiss');
    } catch (_) {
      if (backup != null && !state.insights.any((i) => i.id == insightId)) {
        state = state.copyWith(
          insights: <ProactiveInsightModel>[backup, ...state.insights],
        );
      }
      onServerError?.call('Bildirim kapatılamadı, tekrar dener misin?');
    }
  }

  void undoDismiss(String insightId) {
    final timer = _pendingDismissTimers.remove(insightId);
    timer?.cancel();
    final backup = _pendingDismissItems.remove(insightId);
    if (backup != null && !state.insights.any((i) => i.id == insightId)) {
      state = state.copyWith(
        insights: <ProactiveInsightModel>[backup, ...state.insights],
      );
    }
  }
}

final notificationsProvider =
    NotifierProvider<NotificationsNotifier, NotificationsState>(
      NotificationsNotifier.new,
    );
