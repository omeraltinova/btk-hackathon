import 'package:cuzdan_kocu/core/api/api_client.dart';
import 'package:cuzdan_kocu/core/api/api_exception.dart';
import 'package:cuzdan_kocu/core/models/finance_models.dart';
import 'package:cuzdan_kocu/core/models/json_readers.dart';

JsonMap _asMap(Object? value) {
  if (value is JsonMap) return value;
  throw const ApiException(0, 'Sunucudan beklenmeyen bir yanıt geldi.');
}

List<JsonMap> _asList(Object? value) {
  if (value is List<dynamic>) return value.whereType<JsonMap>().toList(growable: false);
  throw const ApiException(0, 'Sunucudan beklenmeyen bir yanıt geldi.');
}

/// Body of `POST /api/saving-goals` for a birikim (accumulation) goal.
class AccumulationGoalInput {
  const AccumulationGoalInput({
    required this.title,
    required this.targetAmount,
    required this.currentAmount,
    required this.targetDate,
  });

  /// Null lets the backend pick its default title.
  final String? title;

  /// API decimal string, e.g. `20000.00`.
  final String targetAmount;
  final String currentAmount;

  /// UTC ISO-8601 instant: noon in Istanbul on the chosen day.
  final String targetDate;

  JsonMap toJson() => <String, dynamic>{
    'goal_type': 'accumulation',
    'title': title,
    'target_amount': targetAmount,
    'current_amount': currentAmount,
    'target_date': targetDate,
  };
}

/// Body of `POST /api/saving-goals` for a tasarruf (expense reduction) goal.
class ExpenseReductionGoalInput {
  const ExpenseReductionGoalInput({
    required this.categoryId,
    required this.targetReductionPercent,
  });

  final String categoryId;

  /// API decimal string between 1 and 50, e.g. `15` or `12.5`.
  final String targetReductionPercent;

  JsonMap toJson() => <String, dynamic>{
    'goal_type': 'expense_reduction',
    'category_id': categoryId,
    'target_reduction_percent': targetReductionPercent,
  };
}

/// Saving goal endpoints (`/api/saving-goals`) plus the categories and recent
/// transactions the goal screens need. Calls follow the active profile, as on the web.
class SavingGoalsRepository {
  const SavingGoalsRepository(this._api);

  final ApiClient _api;

  Future<List<Category>> categories() async {
    final json = await _api.getJson('/api/categories');
    return _asList(json).map(Category.fromJson).toList(growable: false);
  }

  /// Loads the goal list, then one progress call per goal, like the web does.
  Future<List<SavingGoalProgress>> goalsWithProgress() async {
    final json = await _api.getJson('/api/saving-goals');
    final goals = _asList(json).map(SavingGoal.fromJson).toList(growable: false);
    return Future.wait(goals.map((goal) => progress(goal.id)));
  }

  Future<SavingGoalProgress> progress(String goalId) async {
    final json = await _api.getJson('/api/saving-goals/$goalId/progress');
    return SavingGoalProgress.fromJson(_asMap(json));
  }

  /// The newest 100 transactions, the same window the web uses for related spending.
  Future<List<Transaction>> recentTransactions() async {
    final json = await _api.getJson(
      '/api/transactions',
      query: const <String, String>{'limit': '100'},
    );
    return _asList(json).map(Transaction.fromJson).toList(growable: false);
  }

  Future<SavingGoal> createAccumulation(AccumulationGoalInput input) async {
    final json = await _api.postJson('/api/saving-goals', body: input.toJson());
    return SavingGoal.fromJson(_asMap(json));
  }

  Future<SavingGoal> createExpenseReduction(ExpenseReductionGoalInput input) async {
    final json = await _api.postJson('/api/saving-goals', body: input.toJson());
    return SavingGoal.fromJson(_asMap(json));
  }

  /// `status` is `active`, `paused` or `completed`.
  Future<SavingGoal> updateStatus(String goalId, String status) async {
    final json = await _api.patchJson(
      '/api/saving-goals/$goalId',
      body: <String, dynamic>{'status': status},
    );
    return SavingGoal.fromJson(_asMap(json));
  }

  /// Adds a manual contribution (API decimal string) to an active birikim goal.
  Future<SavingGoal> addContribution(String goalId, String amount) async {
    final json = await _api.patchJson(
      '/api/saving-goals/$goalId',
      body: <String, dynamic>{'contribution_amount': amount},
    );
    return SavingGoal.fromJson(_asMap(json));
  }

  Future<void> delete(String goalId) async {
    await _api.deleteJson('/api/saving-goals/$goalId');
  }
}
