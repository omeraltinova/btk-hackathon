import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:cuzdan_kocu/core/api/api_exception.dart';
import 'package:cuzdan_kocu/core/auth/auth_controller.dart';
import 'package:cuzdan_kocu/core/models/family_models.dart';
import 'package:cuzdan_kocu/features/family/data/family_repository.dart';

/// Parent family data on the Aile screen. [isLoading] stays true until the first load
/// finishes. Later reloads keep the data on screen and only change [loadError].
@immutable
class FamilyState {
  const FamilyState({
    this.members = const <FamilyMember>[],
    this.overview,
    this.isLoading = true,
    this.loadError,
  });

  final List<FamilyMember> members;
  final FamilyOverview? overview;
  final bool isLoading;
  final String? loadError;

  bool get hasData => overview != null || members.isNotEmpty;

  FamilyState copyWith({
    List<FamilyMember>? members,
    FamilyOverview? overview,
    bool? isLoading,
    String? loadError,
    bool clearLoadError = false,
  }) => FamilyState(
    members: members ?? this.members,
    overview: overview ?? this.overview,
    isLoading: isLoading ?? this.isLoading,
    loadError: clearLoadError ? null : (loadError ?? this.loadError),
  );
}

class FamilyController extends Notifier<FamilyState> {
  @override
  FamilyState build() {
    // Family data is parent-scoped, so a profile switch leaves it unchanged. Refetch
    // quietly instead of resetting the state, which would collapse the open details.
    ref.listen<String?>(activeScopeProvider, (previous, next) => unawaited(load()));
    unawaited(load());
    return const FamilyState();
  }

  /// Reloads the member list and the overview. Failures are kept in [FamilyState.loadError].
  Future<void> load() async {
    try {
      final snapshot = await ref.read(familyRepositoryProvider).snapshot();
      if (!ref.mounted) return;
      state = state.copyWith(
        members: snapshot.members,
        overview: snapshot.overview,
        isLoading: false,
        clearLoadError: true,
      );
    } on ApiException catch (error) {
      if (!ref.mounted) return;
      state = state.copyWith(isLoading: false, loadError: error.message);
    }
  }

  /// Adds a child profile. Errors propagate to the form.
  Future<void> createChild(ChildCreateInput input) async {
    final created = await ref.read(familyRepositoryProvider).createChild(input);
    if (ref.mounted) {
      state = state.copyWith(members: <FamilyMember>[...state.members, created]);
    }
    unawaited(load());
  }

  /// Saves a child profile. Errors propagate to the sheet.
  Future<void> updateChild(String childId, ChildUpdateInput input) async {
    final updated = await ref.read(familyRepositoryProvider).updateChild(childId, input);
    if (ref.mounted) {
      state = state.copyWith(
        members: <FamilyMember>[
          for (final member in state.members) member.user.id == childId ? updated : member,
        ],
      );
    }
    unawaited(load());
  }

  /// Removes a child profile. Closes it first when it is the open profile.
  Future<void> removeChild(String childId) async {
    await ref.read(familyRepositoryProvider).removeChild(childId);
    if (!ref.mounted) return;
    final active = ref.read(authControllerProvider).activeProfile;
    if (active?.user.id == childId) {
      await ref.read(authControllerProvider.notifier).clearActiveProfile();
    }
    if (ref.mounted) {
      state = state.copyWith(
        members: <FamilyMember>[
          for (final member in state.members)
            if (member.user.id != childId) member,
        ],
      );
    }
    unawaited(load());
  }
}

final familyControllerProvider = NotifierProvider.autoDispose<FamilyController, FamilyState>(
  FamilyController.new,
);
