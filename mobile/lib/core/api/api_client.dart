import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';

/// Thin typed client for the FastAPI backend — the Dart counterpart of
/// `frontend/lib/api.ts` + `frontend/lib/sse.ts`.
///
/// - Bearer token comes from the active profile (family-switched child) or the
///   session, exactly like the web `getBackendToken(useActiveProfile)`.
/// - Turkish error mapping matches `describeError()` so the mobile app shows
///   the same messages as the web client.
/// - SSE streaming for `/api/chat/stream` parses `data:` blocks delimited by
///   blank lines, same event contract as the web `streamChat`.

class ApiError implements Exception {
  ApiError(this.status, this.detail);

  final int status;
  final String detail;

  @override
  String toString() => detail;
}

String describeApiError(int status, String? raw) {
  if (raw != null && raw.trim().isNotEmpty) return raw;
  if (status == 0) {
    return 'Sunucuya ulaşılamadı, internet bağlantını kontrol et.';
  }
  if (status == 401) return 'Oturum süresi dolmuş olabilir, tekrar giriş yap.';
  if (status == 403) return 'Bu işlem için yetkin yok.';
  if (status == 404) return 'Aradığın şey bulunamadı.';
  if (status >= 500) {
    return 'Sunucuda bir sorun çıktı, biraz sonra tekrar dener misin?';
  }
  return 'Bir sorun çıktı, tekrar dener misin?';
}

/// Supplies the JWT to attach. Implemented by AppState so the client never
/// touches storage directly.
typedef TokenProvider = Future<String?> Function({bool useActiveProfile});

class ApiClient {
  ApiClient({required this.baseUrl, required this.tokenProvider});

  /// e.g. `http://localhost:8000` — configurable at build/run time because the
  /// backend lives on the user's own machine or a VPS.
  final String baseUrl;
  final TokenProvider tokenProvider;

  final http.Client _http = http.Client();

  Uri _uri(String path) =>
      path.startsWith('http') ? Uri.parse(path) : Uri.parse('$baseUrl$path');

  Future<Map<String, String>> _headers({
    bool useActiveProfile = true,
    Map<String, String>? extra,
    bool jsonBody = false,
  }) async {
    final headers = <String, String>{'Accept': 'application/json'};
    if (extra != null) headers.addAll(extra);
    if (jsonBody) headers['Content-Type'] = 'application/json';
    final token = await tokenProvider(useActiveProfile: useActiveProfile);
    if (token != null && token.isNotEmpty) {
      headers['Authorization'] = 'Bearer $token';
    }
    return headers;
  }

  ApiError _errorFrom(http.Response response) {
    String? detail;
    try {
      final payload = jsonDecode(utf8.decode(response.bodyBytes));
      if (payload is Map && payload['detail'] is String) {
        detail = payload['detail'] as String;
      }
    } catch (_) {
      // Non-JSON error bodies fall back to the generic Turkish message.
    }
    return ApiError(response.statusCode, describeApiError(response.statusCode, detail));
  }

  /// Standard JSON request. [T] is produced by [parse] from the decoded body;
  /// for 204 responses `null` is passed to [parse].
  Future<T> request<T>(
    String path, {
    String method = 'GET',
    Object? body,
    Map<String, String>? headers,
    bool useActiveProfile = true,
    required T Function(Object? payload) parse,
  }) async {
    http.Response response;
    try {
      final uri = _uri(path);
      final h = await _headers(
        useActiveProfile: useActiveProfile,
        extra: headers,
        jsonBody: body != null,
      );
      final encoded = body == null ? null : jsonEncode(body);
      response = await switch (method) {
        'POST' => _http.post(uri, headers: h, body: encoded),
        'PATCH' => _http.patch(uri, headers: h, body: encoded),
        'PUT' => _http.put(uri, headers: h, body: encoded),
        'DELETE' => _http.delete(uri, headers: h, body: encoded),
        _ => _http.get(uri, headers: h),
      };
    } on SocketException {
      throw ApiError(0, describeApiError(0, null));
    } on http.ClientException {
      throw ApiError(0, describeApiError(0, null));
    }

    if (!response.ok && response.statusCode != 204) {
      throw _errorFrom(response);
    }
    if (response.statusCode == 204 || response.bodyBytes.isEmpty) {
      return parse(null);
    }
    // Body decode/parse failures surface as ApiError so screens' existing
    // `on ApiError` error UI handles them instead of hanging on an
    // unhandled TypeError/FormatException.
    try {
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      return parse(decoded);
    } on ApiError {
      rethrow;
    } catch (_) {
      throw ApiError(
        response.statusCode,
        'Sunucudan beklenmeyen bir yanıt geldi, tekrar dener misin?',
      );
    }
  }

  /// Convenience wrapper producing decoded JSON without a custom parser.
  Future<T> requestJson<T>(
    String path, {
    String method = 'GET',
    Object? body,
    Map<String, String>? headers,
    bool useActiveProfile = true,
    required T Function(dynamic json) fromJson,
  }) =>
      request<T>(
        path,
        method: method,
        body: body,
        headers: headers,
        useActiveProfile: useActiveProfile,
        parse: fromJson,
      );

  /// Multipart upload (receipt image / voice clip). [fileField] is the form
  /// field name the backend expects.
  Future<T> upload<T>(
    String path, {
    required String fileField,
    required List<int> bytes,
    required String filename,
    String? contentType,
    Map<String, String>? fields,
    bool useActiveProfile = true,
    required T Function(dynamic json) parse,
  }) async {
    final request = http.MultipartRequest('POST', _uri(path));
    final headers = await _headers(useActiveProfile: useActiveProfile);
    headers.remove('Content-Type');
    request.headers.addAll(headers);
    if (fields != null) request.fields.addAll(fields);
    request.files.add(http.MultipartFile.fromBytes(
      fileField,
      bytes,
      filename: filename,
      contentType: contentType != null ? MediaType.parse(contentType) : null,
    ));

    http.StreamedResponse streamed;
    try {
      streamed = await request.send();
    } on SocketException {
      throw ApiError(0, describeApiError(0, null));
    } on http.ClientException {
      throw ApiError(0, describeApiError(0, null));
    }
    final response = await http.Response.fromStream(streamed);
    if (!response.ok) throw _errorFrom(response);
    try {
      return parse(jsonDecode(utf8.decode(response.bodyBytes)));
    } on ApiError {
      rethrow;
    } catch (_) {
      throw ApiError(
        response.statusCode,
        'Sunucudan beklenmeyen bir yanıt geldi, tekrar dener misin?',
      );
    }
  }

  /// Binary download (export ZIP, DOCX report, TTS audio). Pass [body] to
  /// POST instead of GET — TTS takes a JSON payload and returns WAV bytes.
  Future<List<int>> downloadBytes(
    String path, {
    bool useActiveProfile = true,
    Object? body,
  }) async {
    final headers = await _headers(
      useActiveProfile: useActiveProfile,
      extra: {'Accept': 'application/octet-stream'},
    );
    http.Response response;
    try {
      if (body == null) {
        response = await _http.get(_uri(path), headers: headers);
      } else {
        response = await _http.post(
          _uri(path),
          headers: {...headers, 'Content-Type': 'application/json'},
          body: jsonEncode(body),
        );
      }
    } on SocketException {
      throw ApiError(0, describeApiError(0, null));
    } on http.ClientException {
      throw ApiError(0, describeApiError(0, null));
    }
    if (!response.ok) throw _errorFrom(response);
    return response.bodyBytes;
  }

  // -------------------------------------------------------------------------
  // SSE — /api/chat/stream
  // -------------------------------------------------------------------------

  /// POST a chat payload and yield decoded SSE events as they arrive.
  /// Event shape matches `ChatStreamEvent` in `frontend/lib/types.ts`; events
  /// are surfaced as raw `Map<String, dynamic>` and interpreted by the caller.
  Stream<Map<String, dynamic>> streamChat(
    Map<String, dynamic> payload, {
    bool useActiveProfile = true,
  }) async* {
    final token = await tokenProvider(useActiveProfile: useActiveProfile);
    if (token == null || token.isEmpty) {
      throw ApiError(401, 'Oturum bulunamadı, tekrar giriş yap.');
    }

    final request = http.Request('POST', _uri('/api/chat/stream'))
      ..headers.addAll({
        'Accept': 'text/event-stream',
        'Authorization': 'Bearer $token',
        'Content-Type': 'application/json',
      })
      ..body = jsonEncode(payload);

    http.StreamedResponse response;
    try {
      response = await _http.send(request);
    } on SocketException {
      throw ApiError(0, 'Koç akışı başlatılamadı, internet bağlantını kontrol et.');
    } on http.ClientException {
      throw ApiError(0, 'Koç akışı başlatılamadı, tekrar dener misin?');
    }

    if (!response.ok) {
      final body = await response.stream.bytesToString();
      String? detail;
      try {
        final decoded = jsonDecode(body);
        if (decoded is Map && decoded['detail'] is String) {
          detail = decoded['detail'] as String;
        }
      } catch (_) {/* ignore */}
      throw ApiError(
        response.statusCode,
        detail ?? 'Koç akışı başlatılamadı, tekrar dener misin?',
      );
    }

    // SSE frames are separated by blank lines; each frame may carry several
    // `data:` lines that join with "\n" before JSON decoding — same contract
    // as the web parser.
    var buffer = '';
    await for (final chunk in response.stream.transform(utf8.decoder)) {
      buffer += chunk;
      var splitIndex = buffer.indexOf('\n\n');
      while (splitIndex >= 0) {
        final block = buffer.substring(0, splitIndex);
        buffer = buffer.substring(splitIndex + 2);
        final event = _parseSseBlock(block);
        if (event != null) yield event;
        splitIndex = buffer.indexOf('\n\n');
      }
    }
    final tail = _parseSseBlock(buffer);
    if (tail != null) yield tail;
  }

  Map<String, dynamic>? _parseSseBlock(String block) {
    final data = block
        .split('\n')
        .where((line) => line.startsWith('data:'))
        .map((line) => line.substring(5).trimLeft())
        .join('\n');
    if (data.isEmpty) return null;
    try {
      final parsed = jsonDecode(data);
      return parsed is Map ? Map<String, dynamic>.from(parsed) : null;
    } catch (_) {
      return null;
    }
  }
}

extension on http.Response {
  bool get ok => statusCode >= 200 && statusCode < 300;
}

extension on http.StreamedResponse {
  bool get ok => statusCode >= 200 && statusCode < 300;
}
