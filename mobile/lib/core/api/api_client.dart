import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../models/json_readers.dart';
import 'api_exception.dart';

/// Resolves the bearer token. `useActiveProfile` mirrors the web helper: when a
/// child profile is active, normal calls use the child token, while family
/// management calls pass `false` to keep the parent identity.
typedef TokenProvider = Future<String?> Function({required bool useActiveProfile});

/// Thin JSON client for the FastAPI backend. Every failure is surfaced as an
/// [ApiException] with a Turkish message; callers never see raw transport errors.
class ApiClient {
  ApiClient({
    required String baseUrl,
    required this.tokenProvider,
    http.Client? httpClient,
    this.onUnauthorized,
    this.timeout = const Duration(seconds: 30),
  }) : _baseUrl = baseUrl.endsWith('/') ? baseUrl.substring(0, baseUrl.length - 1) : baseUrl,
       _client = httpClient ?? http.Client();

  final String _baseUrl;
  final TokenProvider tokenProvider;
  final http.Client _client;

  /// Called on HTTP 401 unless the request sets `notifyUnauthorized: false`
  /// (login and register failures are expected and must not log the user out).
  final void Function()? onUnauthorized;
  final Duration timeout;

  String get baseUrl => _baseUrl;

  Uri uriFor(String path, [Map<String, String>? query]) {
    final uri = Uri.parse('$_baseUrl$path');
    if (query == null || query.isEmpty) return uri;
    return uri.replace(queryParameters: query);
  }

  Future<Object?> getJson(
    String path, {
    Map<String, String>? query,
    bool useActiveProfile = true,
    bool notifyUnauthorized = true,
  }) => _sendJson(
    'GET',
    path,
    query: query,
    useActiveProfile: useActiveProfile,
    notifyUnauthorized: notifyUnauthorized,
  );

  Future<Object?> postJson(
    String path, {
    Object? body,
    bool useActiveProfile = true,
    bool notifyUnauthorized = true,
  }) => _sendJson(
    'POST',
    path,
    body: body,
    useActiveProfile: useActiveProfile,
    notifyUnauthorized: notifyUnauthorized,
  );

  Future<Object?> patchJson(
    String path, {
    Object? body,
    bool useActiveProfile = true,
    bool notifyUnauthorized = true,
  }) => _sendJson(
    'PATCH',
    path,
    body: body,
    useActiveProfile: useActiveProfile,
    notifyUnauthorized: notifyUnauthorized,
  );

  Future<Object?> deleteJson(
    String path, {
    Object? body,
    bool useActiveProfile = true,
    bool notifyUnauthorized = true,
  }) => _sendJson(
    'DELETE',
    path,
    body: body,
    useActiveProfile: useActiveProfile,
    notifyUnauthorized: notifyUnauthorized,
  );

  /// Sends a multipart form (receipt photos, audio clips).
  Future<Object?> postMultipart(
    String path, {
    required List<http.MultipartFile> files,
    Map<String, String> fields = const <String, String>{},
    bool useActiveProfile = true,
    bool notifyUnauthorized = true,
  }) async {
    final request = http.MultipartRequest('POST', uriFor(path))
      ..headers['Accept'] = 'application/json'
      ..fields.addAll(fields)
      ..files.addAll(files);
    await _authorize(request, useActiveProfile: useActiveProfile);
    final response = await _run(request, notifyUnauthorized: notifyUnauthorized);
    return _decode(response);
  }

  /// Downloads a binary body (ZIP export, DOCX report, WAV audio).
  Future<Uint8List> getBytes(
    String path, {
    Map<String, String>? query,
    bool useActiveProfile = true,
    bool notifyUnauthorized = true,
  }) async {
    final request = http.Request('GET', uriFor(path, query))
      ..headers['Accept'] = 'application/octet-stream';
    await _authorize(request, useActiveProfile: useActiveProfile);
    final response = await _run(request, notifyUnauthorized: notifyUnauthorized);
    _ensureSuccess(response);
    return response.bodyBytes;
  }

  /// POSTs JSON and returns a binary body (TTS audio).
  Future<Uint8List> postForBytes(
    String path, {
    Object? body,
    bool useActiveProfile = true,
    bool notifyUnauthorized = true,
  }) async {
    final request = http.Request('POST', uriFor(path))
      ..headers['Accept'] = 'application/octet-stream'
      ..headers['Content-Type'] = 'application/json'
      ..body = jsonEncode(body ?? const <String, dynamic>{});
    await _authorize(request, useActiveProfile: useActiveProfile);
    final response = await _run(request, notifyUnauthorized: notifyUnauthorized);
    _ensureSuccess(response);
    return response.bodyBytes;
  }

  void close() => _client.close();

  Future<Object?> _sendJson(
    String method,
    String path, {
    Object? body,
    Map<String, String>? query,
    required bool useActiveProfile,
    required bool notifyUnauthorized,
  }) async {
    final request = http.Request(method, uriFor(path, query))
      ..headers['Accept'] = 'application/json';
    if (body != null) {
      request.headers['Content-Type'] = 'application/json';
      request.body = jsonEncode(body);
    }
    await _authorize(request, useActiveProfile: useActiveProfile);
    final response = await _run(request, notifyUnauthorized: notifyUnauthorized);
    return _decode(response);
  }

  Future<void> _authorize(http.BaseRequest request, {required bool useActiveProfile}) async {
    final token = await tokenProvider(useActiveProfile: useActiveProfile);
    if (token != null && token.isNotEmpty) {
      request.headers['Authorization'] = 'Bearer $token';
    }
  }

  Future<http.Response> _run(http.BaseRequest request, {required bool notifyUnauthorized}) async {
    try {
      final streamed = await _client.send(request).timeout(timeout);
      final response = await http.Response.fromStream(streamed).timeout(timeout);
      if (response.statusCode == 401 && notifyUnauthorized) {
        onUnauthorized?.call();
      }
      return response;
    } on TimeoutException {
      throw const ApiException(0, 'Sunucu zamanında yanıt vermedi, tekrar dener misin?');
    } on Exception {
      throw const ApiException(0, 'Sunucuya ulaşılamadı, internet bağlantını kontrol et.');
    }
  }

  Object? _decode(http.Response response) {
    final success = _isSuccess(response.statusCode);
    if (success && (response.statusCode == 204 || response.bodyBytes.isEmpty)) {
      return null;
    }
    Object? payload;
    final contentType = response.headers['content-type'] ?? '';
    if (response.bodyBytes.isNotEmpty && contentType.contains('json')) {
      try {
        payload = jsonDecode(utf8.decode(response.bodyBytes));
      } on FormatException {
        payload = null;
      }
    }
    if (!success) {
      throw ApiException(
        response.statusCode,
        describeApiError(response.statusCode, _detailText(payload)),
      );
    }
    return payload;
  }

  void _ensureSuccess(http.Response response) {
    if (_isSuccess(response.statusCode)) return;
    throw ApiException(response.statusCode, describeApiError(response.statusCode, null));
  }

  static bool _isSuccess(int statusCode) => statusCode >= 200 && statusCode < 300;

  /// Pulls a Turkish `detail` out of a FastAPI error body. Pydantic validation
  /// errors are prefixed with `Value error, `; that prefix is dropped.
  static String? _detailText(Object? payload) {
    if (payload is! Map<String, dynamic>) return null;
    final detail = payload['detail'];
    if (detail is String) return detail;
    if (detail is List<dynamic>) {
      final messages = detail
          .whereType<Map<String, dynamic>>()
          .map((item) => readString(item, 'msg').replaceFirst('Value error, ', '').trim())
          .where((message) => message.isNotEmpty)
          .toList(growable: false);
      return messages.isEmpty ? null : messages.join(' ');
    }
    return null;
  }
}
