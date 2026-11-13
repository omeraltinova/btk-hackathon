import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';

import 'models.dart';

/// Base URL of the FastAPI backend.
///
/// Override at build time with e.g.
/// `flutter run --dart-define=API_URL=http://192.168.1.10:8000`.
/// Android emulators reach the host via 10.0.2.2; physical devices need the
/// machine's LAN IP.
const String apiBaseUrl = String.fromEnvironment(
  'API_URL',
  defaultValue: 'http://localhost:8000',
);

/// Thrown for transport failures and non-2xx responses.
/// [message] is always Turkish and safe to show to the user.
class ApiError implements Exception {
  ApiError(this.status, this.message);

  final int status;
  final String message;

  @override
  String toString() => message;
}

String _describeError(int status, String? raw) {
  if (raw != null && raw.trim().isNotEmpty) return raw;
  if (status == 0) return 'Sunucuya ulaşılamadı, internet bağlantını kontrol et.';
  if (status == 401) return 'Oturum süresi dolmuş olabilir, tekrar giriş yap.';
  if (status == 403) return 'Bu işlem için yetkin yok.';
  if (status == 404) return 'Aradığın şey bulunamadı.';
  if (status >= 500) return 'Sunucuda bir sorun çıktı, biraz sonra tekrar dener misin?';
  return 'Bir sorun çıktı, tekrar dener misin?';
}

/// Resolves the current bearer token (active child profile token when one is
/// selected, mirroring the web `useActiveProfile` behavior).
typedef TokenProvider = Future<String?> Function();

/// Typed HTTP client for the FastAPI backend. Mirrors `frontend/lib/api.ts`:
/// JSON bodies are encoded automatically, auth is attached, and backend
/// Turkish `detail` messages surface directly.
class ApiClient {
  ApiClient({required this.getToken, http.Client? httpClient})
      : _http = httpClient ?? http.Client();

  final TokenProvider getToken;
  final http.Client _http;

  String get baseUrl => apiBaseUrl;

  Future<Map<String, String>> _headers({
    Map<String, String>? extra,
    bool json = true,
  }) async {
    final headers = <String, String>{'Accept': 'application/json', ...?extra};
    if (json) headers['Content-Type'] = 'application/json';
    final token = await getToken();
    if (token != null && token.isNotEmpty) {
      headers['Authorization'] = 'Bearer $token';
    }
    return headers;
  }

  Never _throwError(http.Response response) {
    String? detail;
    try {
      final payload = jsonDecode(response.body);
      if (payload is Map && payload['detail'] is String) {
        detail = payload['detail'] as String;
      }
    } catch (_) {
      // Fall through to the generic Turkish message.
    }
    throw ApiError(response.statusCode, _describeError(response.statusCode, detail));
  }

  /// GET returning decoded JSON (`Map` or `List`). 204 returns null.
  Future<dynamic> getJson(String path, {Map<String, String>? query}) async {
    final uri = Uri.parse('$apiBaseUrl$path').replace(queryParameters: query);
    late http.Response response;
    try {
      response = await _http.get(uri, headers: await _headers());
    } catch (_) {
      throw ApiError(0, _describeError(0, null));
    }
    if (response.statusCode == 204) return null;
    if (response.statusCode < 200 || response.statusCode >= 300) {
      _throwError(response);
    }
    return jsonDecode(response.body);
  }

  /// POST/PATCH/PUT/DELETE with an optional JSON body, returning decoded JSON.
  /// 204 returns null.
  Future<dynamic> sendJson(
    String method,
    String path, {
    Map<String, dynamic>? body,
  }) async {
    final uri = Uri.parse('$apiBaseUrl$path');
    late http.Response response;
    try {
      final request =
          http.Request(method, uri)..headers.addAll(await _headers());
      if (body != null) request.body = jsonEncode(body);
      final streamed = await _http.send(request);
      response = await http.Response.fromStream(streamed);
    } catch (e) {
      if (e is ApiError) rethrow;
      throw ApiError(0, _describeError(0, null));
    }
    if (response.statusCode == 204) return null;
    if (response.statusCode < 200 || response.statusCode >= 300) {
      _throwError(response);
    }
    if (response.body.isEmpty) return null;
    return jsonDecode(response.body);
  }

  /// Multipart file upload (receipts: field `file`; STT: field `audio`).
  Future<Map<String, dynamic>> uploadFile({
    required String path,
    required String field,
    required String filePath,
    required String filename,
    String? contentType,
    Map<String, String>? fields,
  }) async {
    final request =
        http.MultipartRequest('POST', Uri.parse('$apiBaseUrl$path'));
    request.headers.addAll(await _headers(json: false));
    if (fields != null) request.fields.addAll(fields);
    request.files.add(
      await http.MultipartFile.fromPath(field, filePath,
          filename: filename,
          contentType:
              contentType != null ? MediaType.parse(contentType) : null),
    );
    late http.StreamedResponse streamed;
    try {
      streamed = await _http.send(request);
    } catch (_) {
      throw ApiError(0, _describeError(0, null));
    }
    final response = await http.Response.fromStream(streamed);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      _throwError(response);
    }
    return jsonDecode(response.body) as Map<String, dynamic>;
  }

  /// Binary download (exports ZIP, generated reports, TTS audio).
  Future<Uint8List> downloadBytes(String path,
      {Map<String, dynamic>? jsonBody, String method = 'GET'}) async {
    final uri = Uri.parse(path.startsWith('http') ? path : '$apiBaseUrl$path');
    late http.Response response;
    try {
      final request = http.Request(method, uri)
        ..headers.addAll(await _headers());
      if (jsonBody != null) request.body = jsonEncode(jsonBody);
      final streamed = await _http.send(request);
      response = await http.Response.fromStream(streamed);
    } catch (e) {
      if (e is ApiError) rethrow;
      throw ApiError(0, _describeError(0, null));
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      _throwError(response);
    }
    return response.bodyBytes;
  }

  /// Streams `POST /api/chat/stream` SSE events. Each frame is
  /// `event: <type>\ndata: <json>\n\n`; dispatch on the JSON `type` field.
  /// The stream closes after the `done` event.
  Stream<ChatStreamEvent> streamChat(Map<String, dynamic> payload) async* {
    final token = await getToken();
    if (token == null || token.isEmpty) {
      throw ApiError(401, 'Oturum bulunamadı, tekrar giriş yap.');
    }
    final request = http.Request(
      'POST',
      Uri.parse('$apiBaseUrl/api/chat/stream'),
    )
      ..headers['Accept'] = 'text/event-stream'
      ..headers['Authorization'] = 'Bearer $token'
      ..headers['Content-Type'] = 'application/json'
      ..body = jsonEncode(payload);

    late http.StreamedResponse streamed;
    try {
      streamed = await _http.send(request);
    } catch (_) {
      throw ApiError(0, _describeError(0, null));
    }
    if (streamed.statusCode < 200 || streamed.statusCode >= 300) {
      final response = await http.Response.fromStream(streamed);
      _throwError(response);
    }

    var buffer = '';
    await for (final chunk
        in streamed.stream.transform(utf8.decoder)) {
      buffer += chunk;
      final blocks = buffer.split('\n\n');
      buffer = blocks.removeLast();
      for (final block in blocks) {
        final event = _parseSseBlock(block);
        if (event != null) {
          yield event;
          if (event.type == 'done') return;
        }
      }
    }
    final finalEvent = _parseSseBlock(buffer);
    if (finalEvent != null) yield finalEvent;
  }

  void close() => _http.close();
}

ChatStreamEvent? _parseSseBlock(String block) {
  final data = block
      .split('\n')
      .where((line) => line.startsWith('data:'))
      .map((line) => line.substring(5).trimLeft())
      .join('\n');
  if (data.isEmpty) return null;
  try {
    final parsed = jsonDecode(data);
    if (parsed is! Map<String, dynamic>) return null;
    if (parsed['type'] is! String) return null;
    if (parsed['conversation_id'] is! String) return null;
    return ChatStreamEvent.fromJson(parsed);
  } catch (_) {
    return null;
  }
}
