import 'dart:async';
import 'dart:convert';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';

import 'api_exception.dart';

/// Thin HTTP client for the Cüzdan Koçu FastAPI backend.
///
/// Responsibilities:
/// - resolve the API base URL (`--dart-define=API_BASE_URL=...` wins);
/// - attach the bearer token supplied by the auth state;
/// - decode JSON and map failures to Turkish [ApiException]s;
/// - expose multipart, binary and SSE helpers.
class ApiClient {
  ApiClient({String? baseUrl, http.Client? httpClient, this.tokenProvider})
    : _baseUrl = baseUrl ?? defaultBaseUrl(),
      _http = httpClient ?? http.Client();

  final http.Client _http;
  String _baseUrl;

  /// Returns the JWT for the active profile, or null for anonymous calls.
  String? Function()? tokenProvider;

  /// Called when the backend rejects the session (401). The app uses this to
  /// clear the cached session and return to the login screen.
  void Function()? onUnauthorized;

  String get baseUrl => _baseUrl;

  set baseUrl(String value) {
    final normalized = value.trim().replaceAll(RegExp(r'/+$'), '');
    if (normalized.isNotEmpty) _baseUrl = normalized;
  }

  static String defaultBaseUrl() {
    const configured = String.fromEnvironment('API_BASE_URL');
    if (configured.isNotEmpty) return configured;
    if (!kIsWeb && Platform.isAndroid) {
      // Android emulator reaches the host machine through 10.0.2.2.
      return 'http://10.0.2.2:8000';
    }
    return 'http://localhost:8000';
  }

  Map<String, String> _headers({
    bool json = true,
    bool auth = true,
    Map<String, String>? extra,
  }) {
    final headers = <String, String>{
      'Accept': 'application/json',
      if (json) 'Content-Type': 'application/json',
      ...?extra,
    };
    if (auth) {
      final token = tokenProvider?.call();
      if (token != null && token.isNotEmpty) {
        headers['Authorization'] = 'Bearer $token';
      }
    }
    return headers;
  }

  Uri _uri(String path, [Map<String, dynamic>? query]) {
    final normalized = path.startsWith('http') ? path : '$_baseUrl$path';
    final uri = Uri.parse(normalized);
    if (query == null || query.isEmpty) return uri;
    final params = <String, String>{};
    query.forEach((key, value) {
      if (value == null) return;
      params[key] = value.toString();
    });
    return uri.replace(queryParameters: {...uri.queryParameters, ...params});
  }

  Future<dynamic> get(
    String path, {
    Map<String, dynamic>? query,
    bool auth = true,
  }) => _send('GET', path, query: query, auth: auth);

  Future<dynamic> post(
    String path, {
    Object? body,
    Map<String, dynamic>? query,
    bool auth = true,
  }) => _send('POST', path, body: body, query: query, auth: auth);

  Future<dynamic> patch(
    String path, {
    Object? body,
    Map<String, dynamic>? query,
    bool auth = true,
  }) => _send('PATCH', path, body: body, query: query, auth: auth);

  Future<dynamic> delete(
    String path, {
    Object? body,
    Map<String, dynamic>? query,
    bool auth = true,
  }) => _send('DELETE', path, body: body, query: query, auth: auth);

  void _checkUnauthorized(int status) {
    if (status == 401) onUnauthorized?.call();
  }

  Future<dynamic> _send(
    String method,
    String path, {
    Object? body,
    Map<String, dynamic>? query,
    bool auth = true,
  }) async {
    final request = http.Request(method, _uri(path, query));
    request.headers.addAll(_headers(auth: auth));
    if (body != null) {
      request.body = body is String ? body : jsonEncode(body);
    }

    http.StreamedResponse response;
    try {
      response = await _http.send(request).timeout(const Duration(seconds: 30));
    } on TimeoutException {
      throw ApiException(0, describeApiError(0, null));
    } catch (_) {
      throw ApiException(0, describeApiError(0, null));
    }

    final bytes = await response.stream.toBytes();
    _checkUnauthorized(response.statusCode);
    if (response.statusCode == 204 || bytes.isEmpty) {
      if (response.statusCode >= 400) {
        throw ApiException(
          response.statusCode,
          describeApiError(response.statusCode, null),
        );
      }
      return null;
    }

    final text = utf8.decode(bytes, allowMalformed: true);
    dynamic payload;
    final contentType = response.headers['content-type'] ?? '';
    if (contentType.contains('application/json')) {
      try {
        payload = jsonDecode(text);
      } catch (_) {
        payload = null;
      }
    }

    if (response.statusCode >= 400) {
      String? detail;
      if (payload is Map && payload['detail'] != null) {
        detail = payload['detail'].toString();
      }
      throw ApiException(
        response.statusCode,
        describeApiError(response.statusCode, detail),
      );
    }

    if (payload == null && text.isNotEmpty) {
      try {
        payload = jsonDecode(text);
      } catch (_) {
        payload = text;
      }
    }
    return payload;
  }

  /// Uploads a multipart file (receipt image / voice clip).
  Future<dynamic> uploadFile(
    String path, {
    required String field,
    required Uint8List bytes,
    required String filename,
    required String contentType,
    Map<String, String> fields = const {},
    bool auth = true,
  }) async {
    final request = http.MultipartRequest('POST', _uri(path));
    request.headers.addAll(_headers(json: false, auth: auth));
    request.fields.addAll(fields);
    request.files.add(
      http.MultipartFile.fromBytes(
        field,
        bytes,
        filename: filename,
        contentType: MediaType.parse(contentType),
      ),
    );

    http.StreamedResponse response;
    try {
      response = await _http.send(request).timeout(const Duration(seconds: 60));
    } on TimeoutException {
      throw ApiException(0, describeApiError(0, null));
    } catch (_) {
      throw ApiException(0, describeApiError(0, null));
    }

    final bodyBytes = await response.stream.toBytes();
    _checkUnauthorized(response.statusCode);
    final text = utf8.decode(bodyBytes, allowMalformed: true);
    dynamic payload;
    try {
      payload = text.isEmpty ? null : jsonDecode(text);
    } catch (_) {
      payload = null;
    }
    if (response.statusCode >= 400) {
      String? detail;
      if (payload is Map && payload['detail'] != null) {
        detail = payload['detail'].toString();
      }
      throw ApiException(
        response.statusCode,
        describeApiError(response.statusCode, detail),
      );
    }
    return payload;
  }

  /// Downloads binary content (ZIP export, DOCX report, TTS audio).
  Future<Uint8List> download(
    String path, {
    Map<String, dynamic>? query,
    bool auth = true,
  }) async {
    final request = http.Request('GET', _uri(path, query));
    request.headers.addAll(_headers(json: false, auth: auth));
    http.StreamedResponse response;
    try {
      response = await _http.send(request).timeout(const Duration(seconds: 60));
    } on TimeoutException {
      throw ApiException(0, describeApiError(0, null));
    } catch (_) {
      throw ApiException(0, describeApiError(0, null));
    }
    final bytes = await response.stream.toBytes();
    _checkUnauthorized(response.statusCode);
    if (response.statusCode >= 400) {
      String? detail;
      try {
        final payload = jsonDecode(utf8.decode(bytes, allowMalformed: true));
        if (payload is Map && payload['detail'] != null) {
          detail = payload['detail'].toString();
        }
      } catch (_) {
        // Non-JSON error body: use the generic Turkish fallback.
      }
      throw ApiException(
        response.statusCode,
        describeApiError(response.statusCode, detail),
      );
    }
    return bytes;
  }

  /// POSTs JSON and returns the raw response bytes (TTS WAV, generated files).
  Future<Uint8List> postDownload(
    String path, {
    Object? body,
    bool auth = true,
  }) async {
    final request = http.Request('POST', _uri(path));
    request.headers.addAll(_headers(json: body != null, auth: auth));
    request.headers['Accept'] = 'audio/wav, application/octet-stream';
    if (body != null) {
      request.body = body is String ? body : jsonEncode(body);
    }
    http.StreamedResponse response;
    try {
      response = await _http.send(request).timeout(const Duration(seconds: 60));
    } on TimeoutException {
      throw ApiException(0, describeApiError(0, null));
    } catch (_) {
      throw ApiException(0, describeApiError(0, null));
    }
    final bytes = await response.stream.toBytes();
    _checkUnauthorized(response.statusCode);
    if (response.statusCode >= 400) {
      String? detail;
      try {
        final payload = jsonDecode(utf8.decode(bytes, allowMalformed: true));
        if (payload is Map && payload['detail'] != null) {
          detail = payload['detail'].toString();
        }
      } catch (_) {
        // Non-JSON error body: generic Turkish fallback.
      }
      throw ApiException(
        response.statusCode,
        describeApiError(response.statusCode, detail),
      );
    }
    return bytes;
  }

  /// POSTs JSON and yields decoded SSE `data:` payloads.
  Stream<Map<String, dynamic>> streamPost(
    String path,
    Map<String, dynamic> body, {
    bool auth = true,
  }) async* {
    final request = http.Request('POST', _uri(path));
    request.headers.addAll(_headers(auth: auth));
    request.headers['Accept'] = 'text/event-stream';
    request.body = jsonEncode(body);

    http.StreamedResponse response;
    try {
      response = await _http.send(request);
    } catch (_) {
      throw ApiException(0, describeApiError(0, null));
    }

    _checkUnauthorized(response.statusCode);
    if (response.statusCode >= 400) {
      final bytes = await response.stream.toBytes();
      String? detail;
      try {
        final payload = jsonDecode(utf8.decode(bytes, allowMalformed: true));
        if (payload is Map && payload['detail'] != null) {
          detail = payload['detail'].toString();
        }
      } catch (_) {
        // ignore
      }
      throw ApiException(
        response.statusCode,
        describeApiError(response.statusCode, detail),
      );
    }

    final buffer = StringBuffer();
    await for (final line
        in response.stream
            .transform(utf8.decoder)
            .transform(const LineSplitter())) {
      if (line.isEmpty) {
        if (buffer.isEmpty) continue;
        final raw = buffer.toString();
        buffer.clear();
        try {
          final decoded = jsonDecode(raw);
          if (decoded is Map<String, dynamic>) yield decoded;
        } catch (_) {
          // Ignore malformed SSE frames rather than killing the stream.
        }
        continue;
      }
      if (line.startsWith('data:')) {
        final data = line.substring(5).trim();
        if (data.isEmpty) continue;
        if (buffer.isNotEmpty) buffer.write('\n');
        buffer.write(data);
      }
    }
    if (buffer.isNotEmpty) {
      try {
        final decoded = jsonDecode(buffer.toString());
        if (decoded is Map<String, dynamic>) yield decoded;
      } catch (_) {
        // ignore trailing partial frame
      }
    }
  }

  void close() => _http.close();
}
