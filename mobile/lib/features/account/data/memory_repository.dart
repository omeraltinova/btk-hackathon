import 'package:cuzdan_kocu/core/api/api_client.dart';
import 'package:cuzdan_kocu/core/api/api_exception.dart';
import 'package:cuzdan_kocu/core/models/json_readers.dart';
import 'package:cuzdan_kocu/core/models/misc_models.dart';

/// Koç hafızası (`/api/memory`): the saved notes the coach keeps for the visible profile.
class MemoryRepository {
  const MemoryRepository(this._api);

  final ApiClient _api;

  Future<List<MemoryEntry>> list() async {
    final json = await _api.getJson('/api/memory');
    return _asList(json).map(MemoryEntry.fromJson).toList(growable: false);
  }

  Future<void> delete(String key) async {
    await _api.deleteJson('/api/memory/${Uri.encodeComponent(key)}');
  }
}

List<JsonMap> _asList(Object? value) {
  if (value is List<dynamic>) {
    return value.whereType<JsonMap>().toList(growable: false);
  }
  throw const ApiException(0, 'Sunucudan beklenmeyen bir yanıt geldi.');
}
