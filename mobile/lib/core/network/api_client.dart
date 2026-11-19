import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:cuzdan_kocu/core/config/app_config.dart';
import 'package:cuzdan_kocu/core/network/api_error.dart';
import 'package:cuzdan_kocu/models/chat_models.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';

typedef TokenResolver = Future<String?> Function({bool useActiveProfile});
typedef BaseUrlResolver = String Function();

/// Typed HTTP + Multipart + Binary + SSE client for the Cüzdan Koçu FastAPI backend.
class ApiClient {
  ApiClient({
    required this.resolveBaseUrl,
    required this.resolveToken,
    http.Client? httpClient,
  }) : _client = httpClient ?? http.Client();

  final BaseUrlResolver resolveBaseUrl;
  final TokenResolver resolveToken;
  final http.Client _client;

  static const Duration _defaultTimeout = Duration(seconds: 30);

  Uri _uri(String pathOrUrl, [Map<String, String>? queryParameters]) {
    final resolved = AppConfig.resolveUrl(pathOrUrl, resolveBaseUrl());
    final uri = Uri.parse(resolved);
    if (queryParameters == null || queryParameters.isEmpty) return uri;
    return uri.replace(
      queryParameters: <String, String>{
        ...uri.queryParameters,
        ...queryParameters,
      },
    );
  }

  Future<Map<String, String>> _headers({
    required bool useActiveProfile,
    bool jsonBody = false,
    String accept = 'application/json',
    bool includeAuth = true,
  }) async {
    final headers = <String, String>{'Accept': accept};
    if (jsonBody) {
      headers['Content-Type'] = 'application/json';
    }
    if (includeAuth) {
      final token = await resolveToken(useActiveProfile: useActiveProfile);
      if (token != null && token.isNotEmpty) {
        headers['Authorization'] = 'Bearer $token';
      }
    }
    return headers;
  }

  String? _extractDetail(List<int> bodyBytes) {
    if (bodyBytes.isEmpty) return null;
    try {
      final decoded = jsonDecode(utf8.decode(bodyBytes));
      if (decoded is Map<String, dynamic> && decoded['detail'] != null) {
        return decoded['detail'].toString();
      }
    } catch (_) {
      // Non-JSON error body falls back to status description.
    }
    return null;
  }

  dynamic _parseJsonResponse(http.Response response) {
    if (response.statusCode == 204) return null;
    if (response.statusCode < 200 || response.statusCode >= 300) {
      final detail = _extractDetail(response.bodyBytes);
      throw ApiError(
        response.statusCode,
        ApiError.describe(response.statusCode, detail),
      );
    }
    if (response.bodyBytes.isEmpty) return null;
    final decoded = utf8.decode(response.bodyBytes);
    return jsonDecode(decoded);
  }

  Future<dynamic> getJson(
    String path, {
    Map<String, String>? queryParameters,
    bool useActiveProfile = true,
    bool includeAuth = true,
  }) async {
    try {
      final response = await _client
          .get(
            _uri(path, queryParameters),
            headers: await _headers(
              useActiveProfile: useActiveProfile,
              includeAuth: includeAuth,
            ),
          )
          .timeout(_defaultTimeout);
      return _parseJsonResponse(response);
    } on ApiError {
      rethrow;
    } catch (_) {
      throw ApiError(0, ApiError.describe(0, null));
    }
  }

  Future<dynamic> postJson(
    String path, {
    Object? body,
    bool useActiveProfile = true,
    bool includeAuth = true,
  }) async {
    try {
      final response = await _client
          .post(
            _uri(path),
            headers: await _headers(
              useActiveProfile: useActiveProfile,
              jsonBody: body != null,
              includeAuth: includeAuth,
            ),
            body: body != null ? jsonEncode(body) : null,
          )
          .timeout(_defaultTimeout);
      return _parseJsonResponse(response);
    } on ApiError {
      rethrow;
    } catch (_) {
      throw ApiError(0, ApiError.describe(0, null));
    }
  }

  Future<dynamic> patchJson(
    String path, {
    Object? body,
    bool useActiveProfile = true,
  }) async {
    try {
      final response = await _client
          .patch(
            _uri(path),
            headers: await _headers(
              useActiveProfile: useActiveProfile,
              jsonBody: body != null,
            ),
            body: body != null ? jsonEncode(body) : null,
          )
          .timeout(_defaultTimeout);
      return _parseJsonResponse(response);
    } on ApiError {
      rethrow;
    } catch (_) {
      throw ApiError(0, ApiError.describe(0, null));
    }
  }

  Future<dynamic> deleteJson(
    String path, {
    Object? body,
    bool useActiveProfile = true,
  }) async {
    try {
      final request = http.Request('DELETE', _uri(path));
      request.headers.addAll(
        await _headers(
          useActiveProfile: useActiveProfile,
          jsonBody: body != null,
        ),
      );
      if (body != null) {
        request.body = jsonEncode(body);
      }
      final streamed = await _client.send(request).timeout(_defaultTimeout);
      final response = await http.Response.fromStream(streamed);
      return _parseJsonResponse(response);
    } on ApiError {
      rethrow;
    } catch (_) {
      throw ApiError(0, ApiError.describe(0, null));
    }
  }

  /// Multipart upload used by `POST /api/receipts/upload` (`fieldName: 'file'`)
  /// and `POST /api/stt` (`fieldName: 'audio'`).
  Future<dynamic> postMultipart(
    String path, {
    required String fieldName,
    required Uint8List bytes,
    required String filename,
    required String contentType,
    bool useActiveProfile = true,
    Duration timeout = const Duration(seconds: 60),
  }) async {
    try {
      final request = http.MultipartRequest('POST', _uri(path));
      final token = await resolveToken(useActiveProfile: useActiveProfile);
      request.headers['Accept'] = 'application/json';
      if (token != null && token.isNotEmpty) {
        request.headers['Authorization'] = 'Bearer $token';
      }
      request.files.add(
        http.MultipartFile.fromBytes(
          fieldName,
          bytes,
          filename: filename,
          contentType: MediaType.parse(contentType),
        ),
      );
      final streamed = await _client.send(request).timeout(timeout);
      final response = await http.Response.fromStream(streamed);
      return _parseJsonResponse(response);
    } on ApiError {
      rethrow;
    } catch (_) {
      throw ApiError(0, ApiError.describe(0, null));
    }
  }

  /// Binary GET used for ZIP exports and private DOCX monthly reports.
  Future<Uint8List> getBytes(
    String pathOrUrl, {
    bool useActiveProfile = true,
  }) async {
    try {
      final response = await _client
          .get(
            _uri(pathOrUrl),
            headers: await _headers(
              useActiveProfile: useActiveProfile,
              accept: 'application/octet-stream',
            ),
          )
          .timeout(const Duration(seconds: 60));
      if (response.statusCode < 200 || response.statusCode >= 300) {
        final detail = _extractDetail(response.bodyBytes);
        throw ApiError(
          response.statusCode,
          ApiError.describe(response.statusCode, detail),
        );
      }
      return response.bodyBytes;
    } on ApiError {
      rethrow;
    } catch (_) {
      throw ApiError(0, ApiError.describe(0, null));
    }
  }

  /// Binary POST used by `POST /api/tts` returning playable WAV audio bytes.
  Future<Uint8List> postBytes(
    String path, {
    required Object body,
    bool useActiveProfile = true,
  }) async {
    try {
      final response = await _client
          .post(
            _uri(path),
            headers: await _headers(
              useActiveProfile: useActiveProfile,
              jsonBody: true,
              accept: 'application/octet-stream',
            ),
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 45));
      if (response.statusCode < 200 || response.statusCode >= 300) {
        final detail = _extractDetail(response.bodyBytes);
        throw ApiError(
          response.statusCode,
          ApiError.describe(response.statusCode, detail),
        );
      }
      return response.bodyBytes;
    } on ApiError {
      rethrow;
    } catch (_) {
      throw ApiError(0, ApiError.describe(0, null));
    }
  }

  /// Streams Server-Sent Events from `POST /api/chat/stream`.
  ///
  /// Uses a dedicated short-lived client per stream when [streamClient] is not
  /// injected so aborting an in-flight stream cleanly closes the socket without
  /// disrupting other concurrent API requests.
  Stream<ChatStreamEvent> streamChat(
    Map<String, dynamic> payload, {
    http.Client? streamClient,
  }) async* {
    final token = await resolveToken(useActiveProfile: true);
    if (token == null || token.isEmpty) {
      throw const ApiError(401, 'Oturum bulunamadı, tekrar giriş yap.');
    }

    final activeClient = streamClient ?? _client;
    final request = http.Request('POST', _uri('/api/chat/stream'));
    request.headers.addAll(<String, String>{
      'Accept': 'text/event-stream',
      'Authorization': 'Bearer $token',
      'Content-Type': 'application/json',
    });
    request.body = jsonEncode(payload);

    http.StreamedResponse response;
    try {
      response = await activeClient
          .send(request)
          .timeout(const Duration(seconds: 90));
    } catch (_) {
      throw const ApiError(0, 'Koç akışı başlatılamadı, tekrar dener misin?');
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      final bytes = await response.stream.toBytes();
      final detail = _extractDetail(bytes);
      throw ApiError(
        response.statusCode,
        detail ?? 'Koç akışı başlatılamadı, tekrar dener misin?',
      );
    }

    var buffer = '';
    await for (final chunk in response.stream.transform(utf8.decoder)) {
      buffer += chunk.replaceAll('\r\n', '\n');
      while (true) {
        final splitIdx = buffer.indexOf('\n\n');
        if (splitIdx == -1) break;
        final block = buffer.substring(0, splitIdx);
        buffer = buffer.substring(splitIdx + 2);
        final event = parseSseBlock(block);
        if (event != null) yield event;
      }
    }

    if (buffer.trim().isNotEmpty) {
      final finalEvent = parseSseBlock(buffer);
      if (finalEvent != null) yield finalEvent;
    }
  }

  /// Exposed for unit testing SSE parsing parity with `frontend/lib/sse.ts`.
  static ChatStreamEvent? parseSseBlock(String block) {
    final dataLines = <String>[];
    for (final line in block.split('\n')) {
      if (line.startsWith('data:')) {
        dataLines.add(line.substring(5).trimLeft());
      }
    }
    if (dataLines.isEmpty) return null;
    final data = dataLines.join('\n');
    try {
      final decoded = jsonDecode(data);
      if (decoded is Map<String, dynamic>) {
        return ChatStreamEvent.tryParse(decoded);
      }
    } catch (_) {
      return null;
    }
    return null;
  }
}
