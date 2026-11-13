import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';

import 'package:cuzdan_kocu/core/api/api_client.dart';
import 'package:cuzdan_kocu/core/api/api_exception.dart';
import 'package:cuzdan_kocu/core/models/finance_models.dart';
import 'package:cuzdan_kocu/core/models/json_readers.dart';

const ApiException _unexpectedResponse = ApiException(0, 'Sunucudan beklenmeyen bir yanıt geldi.');

JsonMap _asMap(Object? value) {
  if (value is JsonMap) return value;
  throw _unexpectedResponse;
}

List<JsonMap> _asList(Object? value) {
  if (value is List<dynamic>) return value.whereType<JsonMap>().toList(growable: false);
  throw _unexpectedResponse;
}

/// Body for create and full update of a transaction. Cleared fields are sent as
/// explicit nulls, because the backend applies only the keys it receives.
class TransactionInput {
  const TransactionInput({
    required this.amount,
    required this.type,
    required this.occurredAt,
    this.categoryId,
    this.merchant,
    this.description,
    this.source = 'manual',
    this.receiptImageUrl,
    this.rawOcrData,
  });

  /// API decimal string, e.g. `1250.50`.
  final String amount;
  final String type;

  /// UTC ISO-8601 string.
  final String occurredAt;
  final String? categoryId;
  final String? merchant;
  final String? description;
  final String source;
  final String? receiptImageUrl;
  final JsonMap? rawOcrData;

  JsonMap toCreateJson() => <String, dynamic>{
    'amount': amount,
    'type': type,
    'occurred_at': occurredAt,
    'category_id': categoryId,
    'merchant': merchant,
    'description': description,
    'source': source,
    'receipt_image_url': receiptImageUrl,
    'raw_ocr_data': rawOcrData,
  };

  JsonMap toUpdateJson() => <String, dynamic>{
    'amount': amount,
    'type': type,
    'occurred_at': occurredAt,
    'category_id': categoryId,
    'merchant': merchant,
    'description': description,
  };
}

/// Body for create and full update of a recurring rule (`/api/subscriptions`).
class SubscriptionInput {
  const SubscriptionInput({
    required this.name,
    required this.amount,
    required this.type,
    required this.billingCycle,
    required this.isActive,
    this.merchant,
    this.recurrenceInterval,
    this.recurrenceUnit,
    this.nextBillingDate,
    this.categoryId,
  });

  final String name;
  final String? merchant;

  /// API decimal string, e.g. `1250.50`.
  final String amount;
  final String type;

  /// `weekly`, `monthly`, `yearly` or `custom`.
  final String billingCycle;

  /// Only sent for `custom`; other cycles derive the interval on the backend.
  final int? recurrenceInterval;
  final String? recurrenceUnit;

  /// `yyyy-MM-dd`.
  final String? nextBillingDate;
  final String? categoryId;
  final bool isActive;

  JsonMap toJson() => <String, dynamic>{
    'name': name,
    'merchant': merchant,
    'amount': amount,
    'type': type,
    'billing_cycle': billingCycle,
    'recurrence_interval': recurrenceInterval,
    'recurrence_unit': recurrenceUnit,
    'next_billing_date': nextBillingDate,
    'category_id': categoryId,
    'is_active': isActive,
  };
}

/// Transactions, categories, recurring rules and receipt upload for the active
/// profile. Every call runs with the active profile token (the backend scopes it).
class TransactionsRepository {
  const TransactionsRepository(this._api);

  final ApiClient _api;

  /// Runs the due-recurring materializer. Best-effort: failures are ignored so the
  /// lists still load when materialization fails.
  Future<void> materialize() async {
    try {
      await _api.postJson('/api/recurring/materialize');
    } on ApiException {
      return;
    }
  }

  Future<List<Transaction>> fetchTransactions() async {
    final json = await _api.getJson('/api/transactions');
    return _asList(json).map(Transaction.fromJson).toList(growable: false);
  }

  Future<Transaction> createTransaction(TransactionInput input) async {
    final json = await _api.postJson('/api/transactions', body: input.toCreateJson());
    return Transaction.fromJson(_asMap(json));
  }

  Future<Transaction> updateTransaction(String id, TransactionInput input) async {
    final json = await _api.patchJson('/api/transactions/$id', body: input.toUpdateJson());
    return Transaction.fromJson(_asMap(json));
  }

  Future<void> deleteTransaction(String id) async {
    await _api.deleteJson('/api/transactions/$id');
  }

  Future<List<Category>> fetchCategories() async {
    final json = await _api.getJson('/api/categories');
    return _asList(json).map(Category.fromJson).toList(growable: false);
  }

  Future<Category> createCategory(String name) async {
    final json = await _api.postJson('/api/categories', body: <String, dynamic>{'name': name});
    return Category.fromJson(_asMap(json));
  }

  Future<List<Subscription>> fetchSubscriptions() async {
    final json = await _api.getJson('/api/subscriptions');
    return _asList(json).map(Subscription.fromJson).toList(growable: false);
  }

  Future<Subscription> createSubscription(SubscriptionInput input) async {
    final json = await _api.postJson('/api/subscriptions', body: input.toJson());
    return Subscription.fromJson(_asMap(json));
  }

  Future<Subscription> updateSubscription(String id, SubscriptionInput input) async {
    final json = await _api.patchJson('/api/subscriptions/$id', body: input.toJson());
    return Subscription.fromJson(_asMap(json));
  }

  Future<Subscription> setSubscriptionActive(String id, {required bool isActive}) async {
    final json = await _api.patchJson(
      '/api/subscriptions/$id',
      body: <String, dynamic>{'is_active': isActive},
    );
    return Subscription.fromJson(_asMap(json));
  }

  Future<void> deleteSubscription(String id) async {
    await _api.deleteJson('/api/subscriptions/$id');
  }

  /// Parses a receipt. Nothing is saved until the user confirms the candidate.
  Future<ReceiptCandidate> uploadReceipt({
    required Uint8List bytes,
    required String filename,
    required String contentType,
  }) async {
    final file = http.MultipartFile.fromBytes(
      'file',
      bytes,
      filename: filename,
      contentType: MediaType.parse(contentType),
    );
    final json = await _api.postMultipart(
      '/api/receipts/upload',
      files: <http.MultipartFile>[file],
    );
    return ReceiptCandidate.fromJson(_asMap(json));
  }
}
