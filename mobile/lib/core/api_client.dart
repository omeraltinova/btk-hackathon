// Typed HTTP, Multipart, Binary, and SSE Stream client for the FastAPI backend.

import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart' hide Category;
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';

import '../models/models.dart';

class ApiError implements Exception {
  const ApiError(this.statusCode, this.detail);

  final int statusCode;
  final String detail;

  @override
  String toString() => detail;
}

typedef TokenResolver = String? Function({required bool useActiveProfile});

class ApiClient {
  ApiClient({
    required this._tokenResolver,
    this._customBaseUrl,
    http.Client? httpClient,
    this.onUnauthorized,
  }) : _client = httpClient ?? http.Client();

  static const String _envBaseUrl = String.fromEnvironment('API_URL');

  final TokenResolver _tokenResolver;
  final http.Client _client;
  final VoidCallback? onUnauthorized;
  String? _customBaseUrl;

  static String get defaultBaseUrl {
    if (_envBaseUrl.isNotEmpty) return _normalizeUrl(_envBaseUrl);
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2:8000';
    }
    return 'http://localhost:8000';
  }

  String get baseUrl {
    final custom = _customBaseUrl?.trim();
    if (custom != null && custom.isNotEmpty) return _normalizeUrl(custom);
    return defaultBaseUrl;
  }

  String? get customBaseUrl => _customBaseUrl;

  void setCustomBaseUrl(String? url) {
    final trimmed = url?.trim();
    _customBaseUrl = (trimmed == null || trimmed.isEmpty)
        ? null
        : _normalizeUrl(trimmed);
  }

  static String _normalizeUrl(String url) {
    var result = url.trim();
    while (result.endsWith('/')) {
      result = result.substring(0, result.length - 1);
    }
    return result;
  }

  Uri _buildUri(String path) {
    if (path.startsWith('http://') || path.startsWith('https://')) {
      return Uri.parse(path);
    }
    final normalizedPath = path.startsWith('/') ? path : '/$path';
    return Uri.parse('$baseUrl$normalizedPath');
  }

  /// Rewrites `localhost` / `127.0.0.1` / `minio` object URLs returned by local
  /// Docker/MinIO to match the configured API host (essential for Android
  /// `10.0.2.2` emulators and physical phones on LAN).
  String resolveMediaUrl(String rawUrl) {
    final trimmed = rawUrl.trim();
    if (trimmed.isEmpty) return trimmed;
    if (trimmed.startsWith('/')) {
      return '$baseUrl$trimmed';
    }
    final parsed = Uri.tryParse(trimmed);
    final apiUri = Uri.tryParse(baseUrl);
    if (parsed == null || apiUri == null || apiUri.host.isEmpty) {
      return trimmed;
    }
    if (parsed.host == 'localhost' ||
        parsed.host == '127.0.0.1' ||
        parsed.host == '0.0.0.0' ||
        parsed.host == 'minio') {
      return parsed.replace(host: apiUri.host).toString();
    }
    return trimmed;
  }

  static String describeError(int status, String? detail) {
    if (detail != null && detail.trim().isNotEmpty) return detail.trim();
    if (status == 0) {
      return 'Sunucuya ulaşılamadı, internet bağlantını kontrol et.';
    }
    if (status == 401) {
      return 'Oturum süresi dolmuş olabilir, tekrar giriş yap.';
    }
    if (status == 403) return 'Bu işlem için yetkin yok.';
    if (status == 404) return 'Aradığın şey bulunamadı.';
    if (status == 413) return 'Dosya boyutu çok büyük (Maks 5 MB).';
    if (status >= 500) {
      return 'Sunucuda bir sorun çıktı, biraz sonra tekrar dener misin?';
    }
    return 'Bir sorun çıktı, tekrar dener misin?';
  }

  Map<String, String> _headers({
    required bool useActiveProfile,
    bool jsonBody = false,
    String accept = 'application/json',
    bool includeAuth = true,
  }) {
    final headers = <String, String>{'Accept': accept};
    if (jsonBody) headers['Content-Type'] = 'application/json';
    if (includeAuth) {
      final token = _tokenResolver(useActiveProfile: useActiveProfile);
      if (token != null && token.isNotEmpty) {
        headers['Authorization'] = 'Bearer $token';
      }
    }
    return headers;
  }

  String? _extractErrorDetail(Uint8List bodyBytes) {
    if (bodyBytes.isEmpty) return null;
    try {
      final decoded = jsonDecode(utf8.decode(bodyBytes));
      if (decoded is Map && decoded['detail'] != null) {
        return decoded['detail'].toString();
      }
    } catch (_) {
      // Non-JSON body falls back to generic Turkish message.
    }
    return null;
  }

  Future<Object?> _requestJson(
    String method,
    String path, {
    Object? body,
    bool useActiveProfile = true,
    bool includeAuth = true,
    bool notifyUnauthorized = true,
  }) async {
    final uri = _buildUri(path);
    final headers = _headers(
      useActiveProfile: useActiveProfile,
      jsonBody: body != null,
      includeAuth: includeAuth,
    );
    final encodedBody = body == null ? null : jsonEncode(body);

    http.Response response;
    try {
      final future = switch (method) {
        'GET' => _client.get(uri, headers: headers),
        'POST' => _client.post(uri, headers: headers, body: encodedBody),
        'PATCH' => _client.patch(uri, headers: headers, body: encodedBody),
        'PUT' => _client.put(uri, headers: headers, body: encodedBody),
        'DELETE' => _client.delete(uri, headers: headers, body: encodedBody),
        _ => _client.get(uri, headers: headers),
      };
      response = await future.timeout(const Duration(seconds: 30));
    } on TimeoutException {
      throw const ApiError(
        0,
        'İstek zaman aşımına uğradı, bağlantını kontrol eder misin?',
      );
    } catch (_) {
      throw ApiError(0, describeError(0, null));
    }

    if (response.statusCode == 204) return null;

    if (response.statusCode < 200 || response.statusCode >= 300) {
      if (response.statusCode == 401 && notifyUnauthorized && includeAuth) {
        onUnauthorized?.call();
      }
      final detail = _extractErrorDetail(response.bodyBytes);
      throw ApiError(
        response.statusCode,
        describeError(response.statusCode, detail),
      );
    }

    if (response.bodyBytes.isEmpty) return null;
    try {
      return jsonDecode(utf8.decode(response.bodyBytes));
    } catch (_) {
      return null;
    }
  }

  Map<String, Object?> _expectMap(Object? raw) {
    if (raw is Map<String, Object?>) return raw;
    if (raw is Map) {
      return raw.map((Object? k, Object? v) => MapEntry(k.toString(), v));
    }
    return const <String, Object?>{};
  }

  List<Map<String, Object?>> _expectListOfMaps(Object? raw) {
    if (raw is! List) return const <Map<String, Object?>>[];
    return raw.map(_expectMap).toList();
  }

  // ===== Health & Auth =====

  Future<Map<String, Object?>> checkHealth() async {
    final res = await _requestJson(
      'GET',
      '/health',
      includeAuth: false,
      notifyUnauthorized: false,
    );
    return _expectMap(res);
  }

  Future<List<DemoAccount>> getDemoAccounts() async {
    final res = await _requestJson(
      'GET',
      '/api/auth/demo-accounts',
      includeAuth: false,
      notifyUnauthorized: false,
    );
    return _expectListOfMaps(res).map(DemoAccount.fromJson).toList();
  }

  Future<TokenResponse> login({
    required String email,
    required String password,
  }) async {
    final res = await _requestJson(
      'POST',
      '/api/auth/login',
      body: <String, Object?>{
        'email': email.trim().toLowerCase(),
        'password': password,
      },
      includeAuth: false,
      notifyUnauthorized: false,
    );
    return TokenResponse.fromJson(_expectMap(res));
  }

  Future<TokenResponse> register({
    required String name,
    required String email,
    required String password,
    required UserRole role,
    String? birthDate,
  }) async {
    final res = await _requestJson(
      'POST',
      '/api/auth/register',
      body: <String, Object?>{
        'name': name.trim(),
        'email': email.trim().toLowerCase(),
        'password': password,
        'role': role.apiValue,
        'birth_date': (birthDate == null || birthDate.trim().isEmpty)
            ? null
            : birthDate,
      },
      includeAuth: false,
      notifyUnauthorized: false,
    );
    return TokenResponse.fromJson(_expectMap(res));
  }

  Future<AuthUser> getMe({bool useActiveProfile = true}) async {
    final res = await _requestJson(
      'GET',
      '/api/auth/me',
      useActiveProfile: useActiveProfile,
    );
    return AuthUser.fromJson(_expectMap(res));
  }

  Future<AuthUser> updateMe({
    required String name,
    required String email,
    required String? birthDate,
    FinanceLevel? financeLevel,
    String? currentPassword,
    String? newPassword,
  }) async {
    final body = <String, Object?>{
      'name': name.trim(),
      'email': email.trim().toLowerCase(),
      'birth_date': (birthDate == null || birthDate.trim().isEmpty)
          ? null
          : birthDate,
    };
    if (financeLevel != null && financeLevel != FinanceLevel.child) {
      body['finance_level'] = financeLevel.apiValue;
    }
    if (currentPassword != null &&
        currentPassword.isNotEmpty &&
        newPassword != null &&
        newPassword.isNotEmpty) {
      body['current_password'] = currentPassword;
      body['new_password'] = newPassword;
    }
    final res = await _requestJson(
      'PATCH',
      '/api/auth/me',
      body: body,
      useActiveProfile: false,
    );
    return AuthUser.fromJson(_expectMap(res));
  }

  Future<void> deleteMe({required String currentPassword}) async {
    await _requestJson(
      'DELETE',
      '/api/auth/me',
      body: <String, Object?>{'current_password': currentPassword},
      useActiveProfile: false,
      notifyUnauthorized: false,
    );
  }

  // ===== Recurring Materializer =====

  Future<int> materializeRecurring() async {
    final res = await _requestJson('POST', '/api/recurring/materialize');
    final map = _expectMap(res);
    final created = map['created'];
    return created is int ? created : 0;
  }

  // ===== Categories & Envelopes =====

  Future<List<Category>> listCategories() async {
    final res = await _requestJson('GET', '/api/categories');
    return _expectListOfMaps(res).map(Category.fromJson).toList();
  }

  Future<Category> createCategory({
    required String name,
    String? icon,
    String? budgetMonthly,
  }) async {
    final res = await _requestJson(
      'POST',
      '/api/categories',
      body: <String, Object?>{
        'name': name.trim(),
        'icon': ?icon,
        'budget_monthly': ?budgetMonthly,
      },
    );
    return Category.fromJson(_expectMap(res));
  }

  Future<Category> createEnvelope({
    required String name,
    required String budgetMonthly,
  }) async {
    final res = await _requestJson(
      'POST',
      '/api/categories/envelopes',
      body: <String, Object?>{
        'name': name.trim(),
        'budget_monthly': budgetMonthly,
      },
    );
    return Category.fromJson(_expectMap(res));
  }

  Future<Category> updateEnvelope({
    required String slug,
    required String budgetMonthly,
  }) async {
    final res = await _requestJson(
      'PATCH',
      '/api/categories/envelopes/${Uri.encodeComponent(slug)}',
      body: <String, Object?>{'budget_monthly': budgetMonthly},
    );
    return Category.fromJson(_expectMap(res));
  }

  Future<void> deleteEnvelope(String slug) async {
    await _requestJson(
      'DELETE',
      '/api/categories/envelopes/${Uri.encodeComponent(slug)}',
    );
  }

  // ===== Transactions & Receipts =====

  Future<List<TransactionItem>> listTransactions({
    int limit = 50,
    int offset = 0,
  }) async {
    final res = await _requestJson(
      'GET',
      '/api/transactions?limit=$limit&offset=$offset',
    );
    return _expectListOfMaps(res).map(TransactionItem.fromJson).toList();
  }

  Future<TransactionSummary> getTransactionSummary() async {
    final res = await _requestJson('GET', '/api/transactions/summary');
    return TransactionSummary.fromJson(_expectMap(res));
  }

  Future<TransactionItem> createTransaction({
    required String amount,
    required TransactionType type,
    String? categoryId,
    String? merchant,
    String? description,
    required String occurredAtIso,
    TransactionSource source = TransactionSource.manual,
    String? receiptImageUrl,
    Map<String, Object?>? rawOcrData,
  }) async {
    final res = await _requestJson(
      'POST',
      '/api/transactions',
      body: <String, Object?>{
        'amount': amount,
        'type': type.apiValue,
        'category_id': (categoryId == null || categoryId.isEmpty)
            ? null
            : categoryId,
        'merchant': (merchant == null || merchant.trim().isEmpty)
            ? null
            : merchant.trim(),
        'description': (description == null || description.trim().isEmpty)
            ? null
            : description.trim(),
        'occurred_at': occurredAtIso,
        'source': source.apiValue,
        'receipt_image_url': ?receiptImageUrl,
        'raw_ocr_data': ?rawOcrData,
      },
    );
    return TransactionItem.fromJson(_expectMap(res));
  }

  Future<TransactionItem> updateTransaction({
    required String id,
    String? amount,
    TransactionType? type,
    String? categoryId,
    bool includeCategory = true,
    String? merchant,
    String? description,
    String? occurredAtIso,
  }) async {
    final body = <String, Object?>{};
    if (amount != null) body['amount'] = amount;
    if (type != null) body['type'] = type.apiValue;
    if (includeCategory) {
      body['category_id'] = (categoryId == null || categoryId.isEmpty)
          ? null
          : categoryId;
    }
    if (merchant != null) body['merchant'] = merchant.trim();
    if (description != null) {
      body['description'] = description.trim().isEmpty
          ? null
          : description.trim();
    }
    if (occurredAtIso != null) body['occurred_at'] = occurredAtIso;

    final res = await _requestJson(
      'PATCH',
      '/api/transactions/$id',
      body: body,
    );
    return TransactionItem.fromJson(_expectMap(res));
  }

  Future<void> deleteTransaction(String id) async {
    await _requestJson('DELETE', '/api/transactions/$id');
  }

  Future<ReceiptCandidate> uploadReceipt({
    required Uint8List bytes,
    required String filename,
    required String contentType,
  }) async {
    final uri = _buildUri('/api/receipts/upload');
    final request = http.MultipartRequest('POST', uri);
    request.headers.addAll(_headers(useActiveProfile: true));
    final mediaParts = contentType.split('/');
    final mediaType = mediaParts.length == 2
        ? MediaType(mediaParts[0], mediaParts[1])
        : MediaType('image', 'jpeg');
    request.files.add(
      http.MultipartFile.fromBytes(
        'file',
        bytes,
        filename: filename,
        contentType: mediaType,
      ),
    );

    http.Response response;
    try {
      final streamed = await _client
          .send(request)
          .timeout(const Duration(seconds: 60));
      response = await http.Response.fromStream(streamed);
    } on TimeoutException {
      throw const ApiError(0, 'Fiş yükleme zaman aşımına uğradı.');
    } catch (_) {
      throw ApiError(0, describeError(0, null));
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      if (response.statusCode == 401) onUnauthorized?.call();
      final detail = _extractErrorDetail(response.bodyBytes);
      throw ApiError(
        response.statusCode,
        describeError(response.statusCode, detail),
      );
    }

    final decoded = jsonDecode(utf8.decode(response.bodyBytes));
    return ReceiptCandidate.fromJson(_expectMap(decoded));
  }

  // ===== Subscriptions (Recurring Income/Expense) =====

  Future<List<SubscriptionItem>> listSubscriptions() async {
    final res = await _requestJson('GET', '/api/subscriptions');
    return _expectListOfMaps(res).map(SubscriptionItem.fromJson).toList();
  }

  Future<SubscriptionItem> createSubscription({
    required String name,
    required String merchant,
    required String amount,
    required TransactionType type,
    required BillingCycle billingCycle,
    int? recurrenceInterval,
    RecurrenceUnit? recurrenceUnit,
    String? nextBillingDate,
    String? categoryId,
    bool isActive = true,
  }) async {
    final res = await _requestJson(
      'POST',
      '/api/subscriptions',
      body: <String, Object?>{
        'name': name.trim(),
        'merchant': merchant.trim(),
        'amount': amount,
        'type': type.apiValue,
        'billing_cycle': billingCycle.apiValue,
        'recurrence_interval': billingCycle == BillingCycle.custom
            ? recurrenceInterval
            : null,
        'recurrence_unit': billingCycle == BillingCycle.custom
            ? recurrenceUnit?.apiValue
            : null,
        'next_billing_date':
            (nextBillingDate == null || nextBillingDate.trim().isEmpty)
            ? null
            : nextBillingDate.trim(),
        'category_id': (categoryId == null || categoryId.isEmpty)
            ? null
            : categoryId,
        'is_active': isActive,
      },
    );
    return SubscriptionItem.fromJson(_expectMap(res));
  }

  Future<SubscriptionItem> updateSubscription({
    required String id,
    required Map<String, Object?> payload,
  }) async {
    final res = await _requestJson(
      'PATCH',
      '/api/subscriptions/$id',
      body: payload,
    );
    return SubscriptionItem.fromJson(_expectMap(res));
  }

  Future<void> deleteSubscription(String id) async {
    await _requestJson('DELETE', '/api/subscriptions/$id');
  }

  // ===== Saving Goals =====

  Future<List<SavingGoal>> listSavingGoals({String? status}) async {
    final query = status == null
        ? ''
        : '?status=${Uri.encodeQueryComponent(status)}';
    final res = await _requestJson('GET', '/api/saving-goals$query');
    return _expectListOfMaps(res).map(SavingGoal.fromJson).toList();
  }

  Future<SavingGoal> createAccumulationGoal({
    required String title,
    required String targetAmount,
    required String currentAmount,
    required String targetDateIso,
  }) async {
    final res = await _requestJson(
      'POST',
      '/api/saving-goals',
      body: <String, Object?>{
        'goal_type': 'accumulation',
        'title': title.trim(),
        'target_amount': targetAmount,
        'current_amount': currentAmount,
        'target_date': targetDateIso,
      },
    );
    return SavingGoal.fromJson(_expectMap(res));
  }

  Future<SavingGoal> createExpenseReductionGoal({
    required String categoryId,
    required String targetReductionPercent,
  }) async {
    final res = await _requestJson(
      'POST',
      '/api/saving-goals',
      body: <String, Object?>{
        'goal_type': 'expense_reduction',
        'category_id': categoryId,
        'target_reduction_percent': targetReductionPercent,
      },
    );
    return SavingGoal.fromJson(_expectMap(res));
  }

  Future<SavingGoalProgress> getSavingGoalProgress(String goalId) async {
    final res = await _requestJson('GET', '/api/saving-goals/$goalId/progress');
    return SavingGoalProgress.fromJson(_expectMap(res));
  }

  Future<SavingGoal> updateSavingGoal({
    required String goalId,
    String? title,
    String? status,
    String? currentAmount,
    String? contributionAmount,
    String? monthlyContribution,
  }) async {
    final body = <String, Object?>{};
    if (title != null) body['title'] = title;
    if (status != null) body['status'] = status;
    if (currentAmount != null) body['current_amount'] = currentAmount;
    if (contributionAmount != null) {
      body['contribution_amount'] = contributionAmount;
    }
    if (monthlyContribution != null) {
      body['monthly_contribution'] = monthlyContribution;
    }
    final res = await _requestJson(
      'PATCH',
      '/api/saving-goals/$goalId',
      body: body,
    );
    return SavingGoal.fromJson(_expectMap(res));
  }

  Future<void> deleteSavingGoal(String goalId) async {
    await _requestJson('DELETE', '/api/saving-goals/$goalId');
  }

  // ===== Proactive Insights =====

  Future<List<ProactiveInsight>> listInsights() async {
    final res = await _requestJson('GET', '/api/insights');
    return _expectListOfMaps(res).map(ProactiveInsight.fromJson).toList();
  }

  Future<List<ProactiveInsight>> refreshInsights() async {
    final res = await _requestJson('POST', '/api/insights/refresh');
    return _expectListOfMaps(res).map(ProactiveInsight.fromJson).toList();
  }

  Future<ProactiveInsight> dismissInsight(String insightId) async {
    final res = await _requestJson('PATCH', '/api/insights/$insightId/dismiss');
    return ProactiveInsight.fromJson(_expectMap(res));
  }

  // ===== Family (always uses parent token, never active child profile!) =====

  Future<List<FamilyMember>> listFamilyMembers() async {
    final res = await _requestJson(
      'GET',
      '/api/family',
      useActiveProfile: false,
    );
    return _expectListOfMaps(res).map(FamilyMember.fromJson).toList();
  }

  Future<FamilyOverview> getFamilyOverview() async {
    final res = await _requestJson(
      'GET',
      '/api/family/overview',
      useActiveProfile: false,
    );
    return FamilyOverview.fromJson(_expectMap(res));
  }

  Future<FamilyMember> createChild({
    required String name,
    required String birthDate,
    required FinanceLevel financeLevel,
  }) async {
    final res = await _requestJson(
      'POST',
      '/api/family/children',
      body: <String, Object?>{
        'name': name.trim(),
        'birth_date': birthDate,
        'finance_level': financeLevel.apiValue,
      },
      useActiveProfile: false,
    );
    return FamilyMember.fromJson(_expectMap(res));
  }

  Future<FamilyMember> updateChild({
    required String childId,
    required String name,
    required String birthDate,
    required FinanceLevel financeLevel,
  }) async {
    final res = await _requestJson(
      'PATCH',
      '/api/family/children/$childId',
      body: <String, Object?>{
        'name': name.trim(),
        'birth_date': birthDate,
        'finance_level': financeLevel.apiValue,
      },
      useActiveProfile: false,
    );
    return FamilyMember.fromJson(_expectMap(res));
  }

  Future<void> deleteChild(String childId) async {
    await _requestJson(
      'DELETE',
      '/api/family/children/$childId',
      useActiveProfile: false,
    );
  }

  Future<TokenResponse> switchToChild(String childId) async {
    final res = await _requestJson(
      'POST',
      '/api/family/switch/$childId',
      useActiveProfile: false,
    );
    return TokenResponse.fromJson(_expectMap(res));
  }

  // ===== Conversations & Memory =====

  Future<List<ConversationListItem>> listConversations({int limit = 50}) async {
    final res = await _requestJson('GET', '/api/conversations?limit=$limit');
    return _expectListOfMaps(res).map(ConversationListItem.fromJson).toList();
  }

  Future<ConversationMessages> getConversationMessages(String id) async {
    final res = await _requestJson('GET', '/api/conversations/$id/messages');
    return ConversationMessages.fromJson(_expectMap(res));
  }

  Future<void> deleteConversation(String id) async {
    await _requestJson('DELETE', '/api/conversations/$id');
  }

  Future<List<MemoryEntry>> listMemory() async {
    final res = await _requestJson('GET', '/api/memory');
    return _expectListOfMaps(res).map(MemoryEntry.fromJson).toList();
  }

  Future<void> deleteMemory(String key) async {
    await _requestJson('DELETE', '/api/memory/${Uri.encodeComponent(key)}');
  }

  // ===== Binary Downloads (ZIP Export, Private DOCX Report, TTS WAV) =====

  Future<Uint8List> _fetchBytes(
    String method,
    String path, {
    Object? body,
    bool useActiveProfile = true,
  }) async {
    final uri = _buildUri(path);
    final headers = _headers(
      useActiveProfile: useActiveProfile,
      jsonBody: body != null,
      accept: 'application/octet-stream',
    );
    final encodedBody = body == null ? null : jsonEncode(body);

    http.Response response;
    try {
      final future = method == 'POST'
          ? _client.post(uri, headers: headers, body: encodedBody)
          : _client.get(uri, headers: headers);
      response = await future.timeout(const Duration(seconds: 60));
    } on TimeoutException {
      throw const ApiError(0, 'İndirme zaman aşımına uğradı.');
    } catch (_) {
      throw ApiError(0, describeError(0, null));
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      if (response.statusCode == 401) onUnauthorized?.call();
      final detail = _extractErrorDetail(response.bodyBytes);
      throw ApiError(
        response.statusCode,
        describeError(response.statusCode, detail),
      );
    }
    return response.bodyBytes;
  }

  Future<Uint8List> downloadExportZip() {
    return _fetchBytes('GET', '/api/exports/all.zip');
  }

  Future<Uint8List> downloadReport(String downloadUrl) {
    return _fetchBytes('GET', downloadUrl);
  }

  Future<Uint8List> synthesizeTts(String text) {
    return _fetchBytes(
      'POST',
      '/api/tts',
      body: <String, Object?>{'text': text},
    );
  }

  // ===== Voice STT & Voice Session =====

  Future<String> transcribeAudio({
    required Uint8List bytes,
    required String filename,
    required String contentType,
  }) async {
    final uri = _buildUri('/api/stt');
    final request = http.MultipartRequest('POST', uri);
    request.headers.addAll(_headers(useActiveProfile: true));
    final cleanType = contentType.split(';').first.trim().toLowerCase();
    final parts = cleanType.split('/');
    final mediaType = parts.length == 2
        ? MediaType(parts[0], parts[1])
        : MediaType('audio', 'wav');
    request.files.add(
      http.MultipartFile.fromBytes(
        'audio',
        bytes,
        filename: filename,
        contentType: mediaType,
      ),
    );

    http.Response response;
    try {
      final streamed = await _client
          .send(request)
          .timeout(const Duration(seconds: 90));
      response = await http.Response.fromStream(streamed);
    } on TimeoutException {
      throw const ApiError(0, 'Ses çözümleme zaman aşımına uğradı.');
    } catch (_) {
      throw ApiError(0, describeError(0, null));
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      if (response.statusCode == 401) onUnauthorized?.call();
      final detail = _extractErrorDetail(response.bodyBytes);
      throw ApiError(
        response.statusCode,
        describeError(response.statusCode, detail),
      );
    }

    final decoded = _expectMap(jsonDecode(utf8.decode(response.bodyBytes)));
    return (decoded['text'] as String? ?? '').trim();
  }

  Future<VoiceSessionResponse> createVoiceSession() async {
    final res = await _requestJson('POST', '/api/voice/session');
    return VoiceSessionResponse.fromJson(_expectMap(res));
  }

  // ===== SSE Chat Stream (`POST /api/chat/stream`) =====

  Future<void> streamChat({
    required String message,
    String? conversationId,
    String? receiptImageBase64,
    String? receiptFilename,
    String? receiptContentType,
    String? approvalId,
    String? approvalDecision,
    required void Function(ChatStreamEvent event) onEvent,
    bool Function()? isCancelled,
  }) async {
    final token = _tokenResolver(useActiveProfile: true);
    if (token == null || token.isEmpty) {
      throw const ApiError(401, 'Oturum bulunamadı, tekrar giriş yap.');
    }

    final uri = _buildUri('/api/chat/stream');
    final request = http.Request('POST', uri);
    request.headers.addAll(<String, String>{
      'Accept': 'text/event-stream',
      'Authorization': 'Bearer $token',
      'Content-Type': 'application/json',
    });
    request.body = jsonEncode(<String, Object?>{
      'message': message,
      'conversation_id': conversationId,
      'receipt_image_base64': receiptImageBase64,
      'receipt_filename': receiptFilename,
      'receipt_content_type': receiptContentType,
      'approval_id': approvalId,
      'approval_decision': approvalDecision,
    });

    http.StreamedResponse streamed;
    try {
      streamed = await _client
          .send(request)
          .timeout(const Duration(seconds: 90));
    } on TimeoutException {
      throw const ApiError(0, 'Koç akışı zaman aşımına uğradı.');
    } catch (_) {
      throw ApiError(0, describeError(0, null));
    }

    if (streamed.statusCode < 200 || streamed.statusCode >= 300) {
      final errBytes = await streamed.stream.toBytes();
      if (streamed.statusCode == 401) onUnauthorized?.call();
      final detail = _extractErrorDetail(errBytes);
      throw ApiError(
        streamed.statusCode,
        detail ?? 'Koç akışı başlatılamadı, tekrar dener misin?',
      );
    }

    var buffer = '';
    await for (final chunk in streamed.stream.transform(utf8.decoder)) {
      if (isCancelled != null && isCancelled()) break;
      buffer += chunk.replaceAll('\r\n', '\n');
      final blocks = buffer.split('\n\n');
      buffer = blocks.removeLast();
      for (final block in blocks) {
        final event = _parseSseBlock(block);
        if (event != null) onEvent(event);
      }
    }
    if (buffer.trim().isNotEmpty && !(isCancelled?.call() ?? false)) {
      final finalEvent = _parseSseBlock(buffer);
      if (finalEvent != null) onEvent(finalEvent);
    }
  }

  ChatStreamEvent? _parseSseBlock(String block) {
    final dataLines = block
        .split('\n')
        .where((String line) => line.startsWith('data:'))
        .map((String line) => line.substring(5).trimLeft())
        .toList();
    if (dataLines.isEmpty) return null;
    final rawJson = dataLines.join('\n');
    if (rawJson.isEmpty) return null;
    try {
      final decoded = jsonDecode(rawJson);
      if (decoded is Map) {
        return ChatStreamEvent.tryParse(_expectMap(decoded));
      }
    } catch (_) {
      return null;
    }
    return null;
  }
}
