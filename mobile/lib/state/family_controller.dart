import 'package:cuzdan_kocu/core/network/api_error.dart';
import 'package:cuzdan_kocu/models/auth_models.dart';
import 'package:cuzdan_kocu/models/family_models.dart';
import 'package:cuzdan_kocu/state/auth_controller.dart';
import 'package:cuzdan_kocu/state/core_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class FamilyState {
  const FamilyState({
    this.members = const <FamilyMemberModel>[],
    this.overview,
    this.isLoading = false,
    this.isSubmitting = false,
    this.switchingChildId,
    this.error,
  });

  final List<FamilyMemberModel> members;
  final FamilyOverviewModel? overview;
  final bool isLoading;
  final bool isSubmitting;
  final String? switchingChildId;
  final String? error;

  List<FamilyMemberModel> get parents =>
      members.where((m) => m.role == 'parent').toList();

  List<FamilyMemberModel> get children =>
      members.where((m) => m.role == 'child').toList();

  FamilyState copyWith({
    List<FamilyMemberModel>? members,
    FamilyOverviewModel? overview,
    bool clearOverview = false,
    bool? isLoading,
    bool? isSubmitting,
    String? switchingChildId,
    bool clearSwitchingChild = false,
    String? error,
    bool clearError = false,
  }) {
    return FamilyState(
      members: members ?? this.members,
      overview: clearOverview ? null : (overview ?? this.overview),
      isLoading: isLoading ?? this.isLoading,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      switchingChildId: clearSwitchingChild
          ? null
          : (switchingChildId ?? this.switchingChildId),
      error: clearError ? null : (error ?? this.error),
    );
  }
}

/// Manages family profiles and parent-only household analytics.
///
/// CRITICAL: Every call passes `useActiveProfile: false` so a parent currently
/// inspecting a child profile can still manage family members and return home.
class FamilyNotifier extends Notifier<FamilyState> {
  @override
  FamilyState build() {
    final auth = ref.watch(authProvider);
    if (auth.isAuthenticated && auth.sessionUser?.role != 'individual') {
      Future<void>.microtask(load);
    }
    return const FamilyState();
  }

  Future<void> load() async {
    final auth = ref.read(authProvider);
    if (!auth.isAuthenticated) return;
    state = state.copyWith(isLoading: true, clearError: true);
    final api = ref.read(apiClientProvider);

    try {
      final rawMembers = await api.getJson(
        '/api/family',
        useActiveProfile: false,
      );
      final members = (rawMembers as List<dynamic>? ?? const <dynamic>[])
          .map((e) => FamilyMemberModel.fromJson(e as Map<String, dynamic>))
          .toList();

      FamilyOverviewModel? overview;
      if (auth.sessionUser?.role == 'parent') {
        try {
          final rawOverview = await api.getJson(
            '/api/family/overview',
            useActiveProfile: false,
          );
          if (rawOverview is Map<String, dynamic>) {
            overview = FamilyOverviewModel.fromJson(rawOverview);
          }
        } catch (_) {
          overview = null;
        }
      }

      state = state.copyWith(
        members: members,
        overview: overview,
        clearOverview: overview == null,
        isLoading: false,
      );
    } on ApiError catch (err) {
      state = state.copyWith(isLoading: false, error: err.detail);
    } catch (_) {
      state = state.copyWith(
        isLoading: false,
        error: 'Aile bilgileri yüklenemedi.',
      );
    }
  }

  Future<void> createChild({
    required String name,
    required String birthDate,
    required String financeLevel,
  }) async {
    state = state.copyWith(isSubmitting: true, clearError: true);
    try {
      await ref
          .read(apiClientProvider)
          .postJson(
            '/api/family/children',
            useActiveProfile: false,
            body: <String, dynamic>{
              'name': name.trim(),
              'birth_date': birthDate,
              'finance_level': financeLevel,
            },
          );
      state = state.copyWith(isSubmitting: false);
      await load();
    } catch (_) {
      state = state.copyWith(isSubmitting: false);
      rethrow;
    }
  }

  Future<void> updateChild({
    required String childId,
    required String name,
    required String birthDate,
    required String financeLevel,
  }) async {
    state = state.copyWith(isSubmitting: true, clearError: true);
    try {
      await ref
          .read(apiClientProvider)
          .patchJson(
            '/api/family/children/$childId',
            useActiveProfile: false,
            body: <String, dynamic>{
              'name': name.trim(),
              'birth_date': birthDate,
              'finance_level': financeLevel,
            },
          );
      state = state.copyWith(isSubmitting: false);
      await load();
    } catch (_) {
      state = state.copyWith(isSubmitting: false);
      rethrow;
    }
  }

  Future<void> deleteChild(String childId) async {
    state = state.copyWith(isSubmitting: true, clearError: true);
    try {
      await ref
          .read(apiClientProvider)
          .deleteJson('/api/family/children/$childId', useActiveProfile: false);
      final activeChild = ref.read(authProvider).activeChildProfile;
      if (activeChild != null && activeChild.user.id == childId) {
        await ref.read(authProvider.notifier).returnToParentProfile();
      }
      state = state.copyWith(isSubmitting: false);
      await load();
    } catch (_) {
      state = state.copyWith(isSubmitting: false);
      rethrow;
    }
  }

  Future<void> switchToChild(FamilyMemberModel child) async {
    state = state.copyWith(switchingChildId: child.id, clearError: true);
    try {
      final raw = await ref
          .read(apiClientProvider)
          .postJson('/api/family/switch/${child.id}', useActiveProfile: false);
      final tokenRes = TokenResponse.fromJson(raw as Map<String, dynamic>);
      await ref.read(authProvider.notifier).switchToChildProfile(tokenRes);
      state = state.copyWith(clearSwitchingChild: true);
    } catch (_) {
      state = state.copyWith(clearSwitchingChild: true);
      rethrow;
    }
  }
}

final familyProvider = NotifierProvider<FamilyNotifier, FamilyState>(
  FamilyNotifier.new,
);
