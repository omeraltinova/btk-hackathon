import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:cuzdan_kocu/core/api/api_client.dart';
import 'package:cuzdan_kocu/core/api/api_exception.dart';
import 'package:cuzdan_kocu/core/auth/auth_controller.dart';
import 'package:cuzdan_kocu/core/models/finance_models.dart';
import 'package:cuzdan_kocu/core/models/json_readers.dart';

final envelopeRepositoryProvider = Provider<EnvelopeRepository>(
  (ref) => EnvelopeRepository(ref.watch(apiClientProvider)),
);

JsonMap _asMap(Object? value) {
  if (value is Map<String, dynamic>) return value;
  throw const ApiException(0, 'Sunucudan beklenmeyen bir yanıt geldi.');
}

/// Zarf (envelope) endpoints for the Zarflar tab. Calls follow the visible
/// profile, as on the web.
class EnvelopeRepository {
  const EnvelopeRepository(this._api);

  final ApiClient _api;

  /// Month summary with the zarf list (`GET /api/transactions/summary`).
  Future<TransactionSummary> summary() async {
    final json = await _api.getJson('/api/transactions/summary');
    return TransactionSummary.fromJson(_asMap(json));
  }

  /// Creates a zarf (`POST /api/categories/envelopes`). A known zarf name opens
  /// the matching system zarf; the backend answers with the category.
  Future<Category> createEnvelope({required String name, required String budgetMonthly}) async {
    final json = await _api.postJson(
      '/api/categories/envelopes',
      body: <String, dynamic>{'name': name, 'budget_monthly': budgetMonthly},
    );
    return Category.fromJson(_asMap(json));
  }

  /// Sets the monthly limit (`PATCH /api/categories/envelopes/{slug}`). `0` closes the zarf.
  Future<void> updateBudget({required String slug, required String budgetMonthly}) async {
    await _api.patchJson(
      _envelopePath(slug),
      body: <String, dynamic>{'budget_monthly': budgetMonthly},
    );
  }

  /// Removes the zarf from the list (`DELETE /api/categories/envelopes/{slug}`).
  /// Existing transactions are kept.
  Future<void> deleteEnvelope(String slug) async {
    await _api.deleteJson(_envelopePath(slug));
  }

  String _envelopePath(String slug) => '/api/categories/envelopes/${Uri.encodeComponent(slug)}';
}
