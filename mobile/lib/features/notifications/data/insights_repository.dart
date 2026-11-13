import 'package:cuzdan_kocu/core/api/api_client.dart';
import 'package:cuzdan_kocu/core/api/api_exception.dart';
import 'package:cuzdan_kocu/core/models/json_readers.dart';
import 'package:cuzdan_kocu/core/models/misc_models.dart';

/// Proactive coach insights (`/api/insights`).
class InsightsRepository {
  const InsightsRepository(this._api);

  final ApiClient _api;

  /// Active (not dismissed) insights for the visible profile, newest first.
  Future<List<ProactiveInsight>> list() async {
    final json = await _api.getJson('/api/insights');
    return _asList(json).map(ProactiveInsight.fromJson).toList(growable: false);
  }

  Future<void> dismiss(String insightId) async {
    await _api.patchJson('/api/insights/${Uri.encodeComponent(insightId)}/dismiss');
  }
}

List<JsonMap> _asList(Object? value) {
  if (value is List<dynamic>) {
    return value.whereType<JsonMap>().toList(growable: false);
  }
  throw const ApiException(0, 'Sunucudan beklenmeyen bir yanıt geldi.');
}
