import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:cuzdan_kocu/core/api/api_client.dart';
import 'package:cuzdan_kocu/core/api/api_exception.dart';
import 'package:cuzdan_kocu/core/auth/auth_controller.dart';
import 'package:cuzdan_kocu/core/models/finance_models.dart';
import 'package:cuzdan_kocu/core/models/json_readers.dart';
import 'package:cuzdan_kocu/core/models/misc_models.dart';

final dashboardApiProvider = Provider<DashboardApi>(
  (ref) => DashboardApi(ref.watch(apiClientProvider)),
);

/// Endpoints read by the Panel overview. Every call goes through the shared
/// [ApiClient], so the bearer token follows the active profile and errors arrive
/// as Turkish [ApiException]s.
class DashboardApi {
  const DashboardApi(this._client);

  final ApiClient _client;

  Future<void> materializeRecurring() async {
    await _client.postJson('/api/recurring/materialize');
  }

  Future<TransactionSummary> summary() async {
    final json = await _client.getJson('/api/transactions/summary');
    return TransactionSummary.fromJson(_asMap(json));
  }

  Future<List<Transaction>> transactions() async {
    final json = await _client.getJson('/api/transactions');
    return _asList(json).map(Transaction.fromJson).toList(growable: false);
  }

  Future<List<Subscription>> subscriptions() async {
    final json = await _client.getJson('/api/subscriptions');
    return _asList(json).map(Subscription.fromJson).toList(growable: false);
  }

  /// All goals, every status. The rail filters to active ones; the badges need all.
  Future<List<SavingGoal>> savingGoals() async {
    final json = await _client.getJson('/api/saving-goals');
    return _asList(json).map(SavingGoal.fromJson).toList(growable: false);
  }

  Future<SavingGoalProgress> goalProgress(String goalId) async {
    final json = await _client.getJson(
      '/api/saving-goals/${Uri.encodeComponent(goalId)}/progress',
    );
    return SavingGoalProgress.fromJson(_asMap(json));
  }

  Future<List<ProactiveInsight>> insights() async {
    final json = await _client.getJson('/api/insights');
    return _asList(json).map(ProactiveInsight.fromJson).toList(growable: false);
  }

  Future<List<ProactiveInsight>> refreshInsights() async {
    final json = await _client.postJson('/api/insights/refresh');
    return _asList(json).map(ProactiveInsight.fromJson).toList(growable: false);
  }

  Future<void> dismissInsight(String insightId) async {
    await _client.patchJson('/api/insights/${Uri.encodeComponent(insightId)}/dismiss');
  }
}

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
