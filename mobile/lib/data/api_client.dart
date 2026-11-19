/// Typed HTTP client for the FastAPI backend — mobile counterpart of
/// `frontend/lib/api.ts`.
///
/// - Reads the active Bearer token (child profile override when set).
/// - Maps transport errors to the same Turkish messages as the web client.
/// - `silent` callers render their own error UI.
library;

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/config.dart';
import 'session.dart';

class ApiException implements Exception {
  final int status;
  final String detail;

  ApiException(this.status, this.detail);

  @override
  String toString() => detail;
}

/// Maps a backend error into a Turkish, user-facing message.
String describeError(int status, String? raw) {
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

class ApiClient {
  final SessionController session;

  ApiClient(this.session, {String? tokenOverride})
    : _tokenOverride = tokenOverride;

  final String? _tokenOverride;

  Map<String, String> _headers({String? accept, String? contentType}) {
    final headers = <String, String>{'Accept': accept ?? 'application/json'};
    if (contentType != null) headers['Content-Type'] = contentType;
    final token = _tokenOverride ?? session.effectiveToken;
    if (token != null) headers['Authorization'] = 'Bearer $token';
    return headers;
  }

  Uri _uri(String path) {
    if (path.startsWith('http')) return Uri.parse(path);
    return Uri.parse('$apiBaseUrl$path');
  }

  Future<dynamic> _decodeJson(HttpClientResponse response) async {
    final body = await response.transform(utf8.decoder).join();
    if (body.isEmpty) return null;
    try {
      return jsonDecode(body);
    } catch (_) {
      return null;
    }
  }

  // JSON GET/POST/PATCH/PUT/DELETE returning decoded JSON.
  Future<T> get<T>(
    String path, {
    bool silent = false,
    Map<String, String>? query,
  }) async {
    var uri = _uri(path);
    if (query != null && query.isNotEmpty) {
      uri = uri.replace(queryParameters: {...uri.queryParameters, ...query});
    }
    final headers = _headers();
    final client = HttpClient();
    try {
      final response = await client.getUrl(uri).then((r) {
        headers.forEach(r.headers.set);
        return r.close();
      });
      final status = response.statusCode;
      final payload = await _decodeJson(response);
      if (status < 200 || status >= 300) {
        final detail = payload is Map<String, dynamic>
            ? payload['detail']
            : null;
        throw ApiException(
          status,
          describeError(status, detail is String ? detail : null),
        );
      }
      return payload as T;
    } on SocketException {
      throw ApiException(0, describeError(0, null));
    } finally {
      client.close();
    }
  }

  Future<T> send<T>(
    String method,
    String path, {
    Object? body,
    bool silent = false,
  }) async {
    final headers = _headers(
      contentType: body != null ? 'application/json' : null,
    );
    final client = HttpClient();
    try {
      final request = await client.openUrl(method, _uri(path));
      headers.forEach(request.headers.set);
      if (body != null) {
        final encoded = utf8.encode(jsonEncode(body));
        request.headers.contentLength = encoded.length;
        request.add(encoded);
      }
      final response = await request.close();
      final status = response.statusCode;
      final payload = await _decodeJson(response);
      if (status < 200 || status >= 300) {
        final detail = payload is Map<String, dynamic>
            ? payload['detail']
            : null;
        throw ApiException(
          status,
          describeError(status, detail is String ? detail : null),
        );
      }
      return payload as T;
    } on SocketException {
      throw ApiException(0, describeError(0, null));
    } finally {
      client.close();
    }
  }

  Future<T> post<T>(String path, {Object? body, bool silent = false}) =>
      send<T>('POST', path, body: body, silent: silent);

  Future<T> patch<T>(String path, {Object? body, bool silent = false}) =>
      send<T>('PATCH', path, body: body, silent: silent);

  Future<T> put<T>(String path, {Object? body, bool silent = false}) =>
      send<T>('PUT', path, body: body, silent: silent);

  Future<void> delete(String path, {Object? body, bool silent = false}) async {
    await send<dynamic>('DELETE', path, body: body, silent: silent);
  }

  /// Multipart upload (receipts: field `file`; STT: field `audio`).
  Future<Map<String, dynamic>> uploadMultipart(
    String path, {
    required String field,
    required Uint8List bytes,
    required String filename,
    required String contentType,
    bool silent = false,
  }) async {
    final headers = _headers();
    final client = HttpClient();
    try {
      final uri = _uri(path);
      final boundary = 'cuzdan-kocu-${DateTime.now().millisecondsSinceEpoch}';
      final request = await client.postUrl(uri);
      headers.forEach(request.headers.set);
      request.headers.set(
        'Content-Type',
        'multipart/form-data; boundary=$boundary',
      );
      final body = <int>[
        ...utf8.encode(
          '--$boundary\r\n'
          'Content-Disposition: form-data; name="$field"; filename="$filename"\r\n'
          'Content-Type: $contentType\r\n\r\n',
        ),
        ...bytes,
        ...utf8.encode('\r\n--$boundary--\r\n'),
      ];
      request.headers.contentLength = body.length;
      request.add(body);
      final response = await request.close();
      final status = response.statusCode;
      final payload = await _decodeJson(response);
      if (status < 200 || status >= 300) {
        final detail = payload is Map<String, dynamic>
            ? payload['detail']
            : null;
        throw ApiException(
          status,
          describeError(status, detail is String ? detail : null),
        );
      }
      return payload is Map<String, dynamic> ? payload : <String, dynamic>{};
    } on SocketException {
      throw ApiException(0, describeError(0, null));
    } finally {
      client.close();
    }
  }

  /// Binary GET (TTS audio, report download) with auth.
  Future<Uint8List> getBytes(String path) async {
    final headers = _headers(accept: 'application/octet-stream');
    final client = HttpClient();
    try {
      final response = await client.getUrl(_uri(path)).then((r) {
        headers.forEach(r.headers.set);
        return r.close();
      });
      final status = response.statusCode;
      if (status < 200 || status >= 300) {
        final payload = await _decodeJson(response);
        final detail = payload is Map<String, dynamic>
            ? payload['detail']
            : null;
        throw ApiException(
          status,
          describeError(status, detail is String ? detail : null),
        );
      }
      final builder = BytesBuilder(copy: false);
      await for (final chunk in response) {
        builder.add(chunk);
      }
      return builder.takeBytes();
    } on SocketException {
      throw ApiException(0, describeError(0, null));
    } finally {
      client.close();
    }
  }

  /// Binary POST (provider-backed TTS) returning raw audio bytes.
  Future<Uint8List> getBytesWithBody(
    String path, {
    required Map<String, dynamic> body,
  }) async {
    final headers = _headers(
      accept: 'application/octet-stream',
      contentType: 'application/json',
    );
    final client = HttpClient();
    try {
      final request = await client.postUrl(_uri(path));
      headers.forEach(request.headers.set);
      final encoded = utf8.encode(jsonEncode(body));
      request.headers.contentLength = encoded.length;
      request.add(encoded);
      final response = await request.close();
      final status = response.statusCode;
      if (status < 200 || status >= 300) {
        final payload = await _decodeJson(response);
        final detail = payload is Map<String, dynamic>
            ? payload['detail']
            : null;
        throw ApiException(
          status,
          describeError(status, detail is String ? detail : null),
        );
      }
      final builder = BytesBuilder(copy: false);
      await for (final chunk in response) {
        builder.add(chunk);
      }
      return builder.takeBytes();
    } on SocketException {
      throw ApiException(0, describeError(0, null));
    } finally {
      client.close();
    }
  }
}

final apiClientProvider = Provider<ApiClient>((ref) {
  final session = ref.watch(sessionProvider.notifier);
  return ApiClient(session);
});
