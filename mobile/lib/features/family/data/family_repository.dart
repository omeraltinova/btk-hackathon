import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:cuzdan_kocu/core/api/api_client.dart';
import 'package:cuzdan_kocu/core/api/api_exception.dart';
import 'package:cuzdan_kocu/core/auth/auth_controller.dart';
import 'package:cuzdan_kocu/core/models/family_models.dart';
import 'package:cuzdan_kocu/core/models/json_readers.dart';

/// The member list and the parent overview, loaded together.
class FamilySnapshot {
  const FamilySnapshot({required this.members, required this.overview});

  final List<FamilyMember> members;
  final FamilyOverview overview;
}

/// Parent-only family endpoints (`/api/family/*`). Every call sends the parent token
/// (`useActiveProfile: false`), so management keeps working while a child profile is
/// open. Opening a child profile (`POST /api/family/switch/{id}`) is an auth action and
/// lives in `AuthController.switchToChild`.
class FamilyRepository {
  const FamilyRepository(this._api);

  final ApiClient _api;

  /// `GET /api/family` and `GET /api/family/overview`, fetched in parallel like the web.
  Future<FamilySnapshot> snapshot() async {
    final responses = await Future.wait<Object?>(<Future<Object?>>[
      _api.getJson('/api/family', useActiveProfile: false),
      _api.getJson('/api/family/overview', useActiveProfile: false),
    ]);
    return FamilySnapshot(
      members: _asList(responses[0]).map(FamilyMember.fromJson).toList(growable: false),
      overview: FamilyOverview.fromJson(_asMap(responses[1])),
    );
  }

  Future<FamilyMember> createChild(ChildCreateInput input) async {
    final json = await _api.postJson(
      '/api/family/children',
      body: input.toJson(),
      useActiveProfile: false,
    );
    return FamilyMember.fromJson(_asMap(json));
  }

  Future<FamilyMember> updateChild(String childId, ChildUpdateInput input) async {
    final json = await _api.patchJson(
      '/api/family/children/$childId',
      body: input.toJson(),
      useActiveProfile: false,
    );
    return FamilyMember.fromJson(_asMap(json));
  }

  Future<void> removeChild(String childId) async {
    await _api.deleteJson('/api/family/children/$childId', useActiveProfile: false);
  }
}

final familyRepositoryProvider = Provider<FamilyRepository>(
  (ref) => FamilyRepository(ref.watch(apiClientProvider)),
);

JsonMap _asMap(Object? value) {
  if (value is JsonMap) return value;
  throw const ApiException(0, 'Sunucudan beklenmeyen bir yanıt geldi.');
}

List<JsonMap> _asList(Object? value) {
  if (value is List<dynamic>) {
    return value.whereType<JsonMap>().toList(growable: false);
  }
  throw const ApiException(0, 'Sunucudan beklenmeyen bir yanıt geldi.');
}
