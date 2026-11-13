import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../core/config.dart';
import 'models/chat_events.dart';
import 'session_store.dart';

/// Mirrors `describeError` from `frontend/lib/api.ts`: backend details are
/// already Turkish; this maps transport-level failures to Turkish messages.
String describeApiError(int status, String? raw) {
  if (raw != null && raw.trim().isNotEmpty) return raw;
  if (status == 0) return 'Sunucuya ulaşılamadı, internet bağlantını kontrol et.';
  if (status == 401) return 'Oturum süresi dolmuş olabilir, tekrar giriş yap.';
  if (status == 403) return 'Bu işlem için yetkin yok.';
  if (status == 404) return 'Aradığın şey bulunamadı.';
  if (status >= 500) return 'Sunucuda bir sorun çıktı, biraz sonra tekrar dener misin?';
  return 'Bir sorun çıktı, tekrar dener misin?';
}

class ApiException implements Exception {
  ApiException(this.status, this.detail);

  final int status;
  final String detail;

  @override
  String toString() => detail;
}

/// Thin typed HTTP client for the FastAPI backend.
///
/// - Reads [SessionStore] for the bearer token (active child profile first).
/// - Surfaces Turkish error messages via [ApiException].
class ApiClient {
  ApiClient({http.Client? client, SessionStore? sessionStore})
      : _client = client ?? http.Client(),
        sessionStore = sessionStore ?? SessionStore.instance;

  final http.Client _client;
  final SessionStore sessionStore;

  Uri _uri(String path) => Uri.parse(
        path.startsWith('http') ? path : '$kApiBaseUrl$path',
      );

  Future<Map<String, String>> _headers({
    bool auth = true,
    bool json = true,
    String accept = 'application/json',
  }) async {
    final Map<String, String> headers = {'Accept': accept};
    if (json) headers['Content-Type'] = 'application/json';
    if (auth) {
      final String? token = await sessionStore.backendToken();
      if (token != null) headers['Authorization'] = 'Bearer $token';
    }
    return headers;
  }

  Future<dynamic> _decode(http.Response response) async {
    if (response.statusCode == 204) return null;
    final String contentType =
        response.headers['content-type'] ?? response.headers['Content-Type'] ?? '';
    if (!contentType.contains('json') || response.bodyBytes.isEmpty) return null;
    try {
      return jsonDecode(utf8.decode(response.bodyBytes));
    } on FormatException {
      return null;
    }
  }

  ApiException _error(int status, dynamic payload) {
    String? detail;
    if (payload is Map<String, dynamic>) {
      final Object? raw = payload['detail'];
      if (raw is String) detail = raw;
    }
    return ApiException(status, describeApiError(status, detail));
  }

  Future<T> get<T>(String path) async {
    final http.Response response = await _client.get(
      _uri(path),
      headers: await _headers(),
    );
    return _handle<T>(response);
  }

  Future<T> post<T>(String path, {Object? body, bool auth = true}) async {
    final http.Response response = await _client.post(
      _uri(path),
      headers: await _headers(auth: auth),
      body: body == null ? null : jsonEncode(body),
    );
    return _handle<T>(response);
  }

  /// POST returning raw bytes (provider-backed TTS WAV audio).
  Future<Uint8List> postBytes(String path, {Object? body}) async {
    final http.Response response = await _client.post(
      _uri(path),
      headers: await _headers(),
      body: body == null ? null : jsonEncode(body),
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      dynamic payload;
      try {
        payload = response.bodyBytes.isEmpty ? null : jsonDecode(response.body);
      } on FormatException {
        payload = null;
      }
      throw _error(response.statusCode, payload);
    }
    return response.bodyBytes;
  }

  Future<T> patch<T>(String path, {Object? body}) async {
    final http.Response response = await _client.patch(
      _uri(path),
      headers: await _headers(),
      body: body == null ? null : jsonEncode(body),
    );
    return _handle<T>(response);
  }

  Future<T> delete<T>(String path) async {
    final http.Response response = await _client.delete(
      _uri(path),
      headers: await _headers(),
    );
    return _handle<T>(response);
  }

  Future<T> _handle<T>(http.Response response) async {
    final dynamic payload = await _decode(response);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw _error(response.statusCode, payload);
    }
    if (payload == null) return null as T;
    return payload as T;
  }

  /// Multipart upload (receipt images, STT audio). Returns the decoded JSON response.
  Future<dynamic> upload(
    String path,
    List<int> fileBytes,
    String filename,
    String contentType, {
    String field = 'file',
  }) async {
    final http.MultipartRequest request = http.MultipartRequest('POST', _uri(path))
      ..headers.addAll(await _headers(json: false))
      ..files.add(http.MultipartFile.fromBytes(
        field,
        fileBytes,
        filename: filename,
        contentType: http.MediaType(contentType.split('/')[0], contentType.split('/')[1]),
      ));
    final http.StreamedResponse streamed = await _client.send(request);
    final String body = await streamed.stream.bytesToString();
    dynamic payload;
    try {
      payload = body.isEmpty ? null : jsonDecode(body);
    } on FormatException {
      payload = null;
    }
    if (streamed.statusCode < 200 || streamed.statusCode >= 300) {
      throw _error(streamed.statusCode, payload);
    }
    return payload;
  }

  /// Download a binary payload (CSV/ZIP exports, report DOCX, TTS audio).
  Future<http.Response> download(String path) async {
    final http.Response response = await _client.get(
      _uri(path),
      headers: await _headers(json: false, accept: 'application/octet-stream'),
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      dynamic payload;
      try {
        payload = response.bodyBytes.isEmpty ? null : jsonDecode(response.body);
      } on FormatException {
        payload = null;
      }
      throw _error(response.statusCode, payload);
    }
    return response;
  }

  /// POST an SSE stream and yield parsed [ChatStreamEvent]s.
  ///
  /// Mirrors `streamChat` from `frontend/lib/sse.ts`: splits on blank lines,
  /// parses `data:` payloads, skips malformed blocks.
  Stream<ChatStreamEvent> streamChatSse(
    String path,
    Map<String, dynamic> body,
  ) async* {
    final http.Request request = http.Request('POST', _uri(path))
      ..headers.addAll(await _headers(accept: 'text/event-stream'))
      ..body = jsonEncode(body);
    final http.StreamedResponse response = await _client.send(request);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      final String errorBody = await response.stream.bytesToString();
      String? detail;
      try {
        final dynamic payload = jsonDecode(errorBody);
        if (payload is Map<String, dynamic> && payload['detail'] is String) {
          detail = payload['detail'] as String;
        }
      } on FormatException {
        detail = null;
      }
      throw ApiException(
        response.statusCode,
        detail ?? 'Koç akışı başlatılamadı, tekrar dener misin?',
      );
    }

    final StringBuffer buffer = StringBuffer();
    await for (final List<int> chunk in response.stream) {
      buffer.write(utf8.decode(chunk, allowMalformed: true));
      final String text = buffer.toString();
      final List<String> blocks = text.split('\n\n');
      buffer
        ..clear()
        ..write(blocks.removeLast());
      for (final String block in blocks) {
        final ChatStreamEvent? event = parseSseBlock(block);
        if (event != null) yield event;
      }
    }
    final ChatStreamEvent? finalEvent = parseSseBlock(buffer.toString());
    if (finalEvent != null) yield finalEvent;
  }

  void close() => _client.close();
}
