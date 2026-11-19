import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';

import '../models/models.dart';

class ApiError implements Exception {
  const ApiError(this.status, this.detail);

  final int status;
  final String detail;

  @override
  String toString() => 'ApiError($status): $detail';
}

typedef TokenLookup = String? Function({required bool useActiveProfile});
typedef BaseUrlLookup = String Function();

String _friendlyStatusFallback(int status) {
  if (status == 401) return 'Oturumun sona ermiş olabilir, tekrar giriş yapar mısın?';
  if (status == 403) return 'Bu işlemi yapmak için yetkin yok.';
  if (status == 404) return 'Aradığın kayıt bulunamadı.';
  if (status == 422) return 'Gönderilen bilgileri kontrol eder misin?';
  return 'Şu an bağlantı kurulamadı, biraz sonra tekrar dener misin?';
}

String _extractErrorDetail(String body, int status) {
  if (body.trim().isNotEmpty) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map<String, dynamic>) {
        final detail = decoded['detail'];
        if (detail is String && detail.trim().isNotEmpty) {
          return detail;
        }
        if (detail is List && detail.isNotEmpty) {
          final first = detail.first;
          if (first is Map && first['msg'] is String) {
            return first['msg'] as String;
          }
        }
      }
    } catch (_) {
      // Ignore non-JSON body.
    }
  }
  return _friendlyStatusFallback(status);
}

/// Parses SSE frame blocks into `ChatStreamEvent` items.
/// Shared pure function so unit tests can verify multi-line & CRLF chunks directly.
List<ChatStreamEvent> parseSseFrames(
  String rawChunk,
  StringBuffer buffer, {
  bool flush = false,
}) {
  buffer.write(rawChunk.replaceAll('\r\n', '\n').replaceAll('\r', '\n'));
  var text = buffer.toString();
  final parts = text.split('\n\n');
  final events = <ChatStreamEvent>[];

  final completeCount = flush ? parts.length : parts.length - 1;
  for (var i = 0; i < completeCount; i++) {
    final block = parts[i].trim();
    if (block.isEmpty) continue;
    final dataLines = <String>[];
    for (final line in block.split('\n')) {
      if (line.startsWith('data:')) {
        dataLines.add(line.substring(5).trim());
      }
    }
    if (dataLines.isEmpty) continue;
    final payloadText = dataLines.join('\n');
    try {
      final decoded = jsonDecode(payloadText);
      if (decoded is Map<String, dynamic>) {
        final ev = ChatStreamEvent.fromJson(decoded);
        if (ev != null) events.add(ev);
      }
    } catch (_) {
      // Ignore malformed trailing fragments cleanly.
    }
  }

  buffer.clear();
  if (!flush && parts.isNotEmpty) {
    buffer.write(parts.last);
  }
  return events;
}

class ApiClient {
  ApiClient({
    required this.baseUrlLookup,
    required this.tokenLookup,
    http.Client? httpClient,
  }) : _client = httpClient ?? http.Client();

  final BaseUrlLookup baseUrlLookup;
  final TokenLookup tokenLookup;
  final http.Client _client;

  Uri buildUri(String path) {
    if (path.startsWith('http://') || path.startsWith('https://')) {
      return Uri.parse(path);
    }
    final normalizedPath = path.startsWith('/') ? path : '/$path';
    return Uri.parse('${baseUrlLookup()}$normalizedPath');
  }

  /// Resolves MinIO/localhost asset URLs so emulators & physical devices using a non-localhost
  /// API host can load images saved by backend cleanly.
  String resolveMediaUrl(String rawUrl) {
    if (rawUrl.isEmpty) return rawUrl;
    if (!rawUrl.startsWith('http://') && !rawUrl.startsWith('https://')) {
      return buildUri(rawUrl).toString();
    }
    final apiUri = Uri.tryParse(baseUrlLookup());
    final mediaUri = Uri.tryParse(rawUrl);
    if (apiUri != null &&
        mediaUri != null &&
        (mediaUri.host == 'localhost' || mediaUri.host == '127.0.0.1') &&
        apiUri.host.isNotEmpty &&
        apiUri.host != 'localhost' &&
        apiUri.host != '127.0.0.1') {
      return mediaUri.replace(host: apiUri.host).toString();
    }
    return rawUrl;
  }

  Map<String, String> _headers({
    bool useActiveProfile = true,
    bool jsonContent = false,
  }) {
    final token = tokenLookup(useActiveProfile: useActiveProfile);
    return <String, String>{
      'Accept': 'application/json',
      if (jsonContent) 'Content-Type': 'application/json',
      if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token',
    };
  }

  Future<dynamic> requestJson(
    String method,
    String path, {
    Object? body,
    bool useActiveProfile = true,
    bool skipAuth = false,
  }) async {
    final uri = buildUri(path);
    final headers = <String, String>{
      'Accept': 'application/json',
      if (body != null) 'Content-Type': 'application/json',
    };
    if (!skipAuth) {
      final token = tokenLookup(useActiveProfile: useActiveProfile);
      if (token != null && token.isNotEmpty) {
        headers['Authorization'] = 'Bearer $token';
      }
    }

    late http.Response response;
    try {
      final req = http.Request(method, uri);
      req.headers.addAll(headers);
      if (body != null) {
        req.body = jsonEncode(body);
      }
      final streamed = await _client.send(req);
      response = await http.Response.fromStream(streamed);
    } catch (_) {
      throw const ApiError(0, 'Sunucuya erişilemedi, bağlantını ve sunucu adresini kontrol eder misin?');
    }

    if (response.statusCode >= 400) {
      final text = utf8.decode(response.bodyBytes, allowMalformed: true);
      throw ApiError(
        response.statusCode,
        _extractErrorDetail(text, response.statusCode),
      );
    }

    if (response.statusCode == 204 || response.bodyBytes.isEmpty) {
      return null;
    }

    final text = utf8.decode(response.bodyBytes, allowMalformed: true);
    if (text.trim().isEmpty) return null;
    return jsonDecode(text);
  }

  Future<T> get<T>(
    String path,
    T Function(dynamic json) parser, {
    bool useActiveProfile = true,
    bool skipAuth = false,
  }) async {
    final data = await requestJson(
      'GET',
      path,
      useActiveProfile: useActiveProfile,
      skipAuth: skipAuth,
    );
    return parser(data);
  }

  Future<T> post<T>(
    String path,
    T Function(dynamic json) parser, {
    Object? body,
    bool useActiveProfile = true,
    bool skipAuth = false,
  }) async {
    final data = await requestJson(
      'POST',
      path,
      body: body,
      useActiveProfile: useActiveProfile,
      skipAuth: skipAuth,
    );
    return parser(data);
  }

  Future<T> patch<T>(
    String path,
    T Function(dynamic json) parser, {
    Object? body,
    bool useActiveProfile = true,
  }) async {
    final data = await requestJson(
      'PATCH',
      path,
      body: body,
      useActiveProfile: useActiveProfile,
    );
    return parser(data);
  }

  Future<void> delete(
    String path, {
    Object? body,
    bool useActiveProfile = true,
  }) async {
    await requestJson(
      'DELETE',
      path,
      body: body,
      useActiveProfile: useActiveProfile,
    );
  }

  Future<T> uploadMultipart<T>(
    String path,
    T Function(dynamic json) parser, {
    required String fieldName,
    required Uint8List bytes,
    required String filename,
    required String contentType,
    bool useActiveProfile = true,
  }) async {
    final uri = buildUri(path);
    final req = http.MultipartRequest('POST', uri);
    final token = tokenLookup(useActiveProfile: useActiveProfile);
    if (token != null && token.isNotEmpty) {
      req.headers['Authorization'] = 'Bearer $token';
    }
    req.files.add(
      http.MultipartFile.fromBytes(
        fieldName,
        bytes,
        filename: filename,
        contentType: MediaType.parse(contentType),
      ),
    );

    late http.Response response;
    try {
      final streamed = await _client.send(req);
      response = await http.Response.fromStream(streamed);
    } catch (_) {
      throw const ApiError(0, 'Dosya yüklenirken bağlantı kurulamadı.');
    }

    if (response.statusCode >= 400) {
      final text = utf8.decode(response.bodyBytes, allowMalformed: true);
      throw ApiError(
        response.statusCode,
        _extractErrorDetail(text, response.statusCode),
      );
    }
    final text = utf8.decode(response.bodyBytes, allowMalformed: true);
    return parser(jsonDecode(text));
  }

  Future<Uint8List> downloadBytes(
    String path, {
    String method = 'GET',
    Object? body,
    bool useActiveProfile = true,
  }) async {
    final uri = buildUri(path);
    final req = http.Request(method, uri);
    req.headers.addAll(_headers(useActiveProfile: useActiveProfile, jsonContent: body != null));
    if (body != null) {
      req.body = jsonEncode(body);
    }

    late http.StreamedResponse streamed;
    try {
      streamed = await _client.send(req);
    } catch (_) {
      throw const ApiError(0, 'Dosya indirilemedi, bağlantıyı kontrol eder misin?');
    }
    final bytes = await streamed.stream.toBytes();
    if (streamed.statusCode >= 400) {
      final text = utf8.decode(bytes, allowMalformed: true);
      throw ApiError(
        streamed.statusCode,
        _extractErrorDetail(text, streamed.statusCode),
      );
    }
    return bytes;
  }

  /// Streams `/api/chat/stream` SSE events and yields each parsed `ChatStreamEvent`.
  Stream<ChatStreamEvent> streamChat(
    Map<String, dynamic> payload, {
    bool useActiveProfile = true,
  }) async* {
    final uri = buildUri('/api/chat/stream');
    final req = http.Request('POST', uri);
    req.headers.addAll(<String, String>{
      'Accept': 'text/event-stream',
      'Content-Type': 'application/json',
      ..._headers(useActiveProfile: useActiveProfile),
    });
    req.body = jsonEncode(payload);

    late http.StreamedResponse response;
    try {
      response = await _client.send(req);
    } catch (_) {
      throw const ApiError(0, 'Koç akışına bağlanılamadı, tekrar dener misin?');
    }

    if (response.statusCode >= 400) {
      final bytes = await response.stream.toBytes();
      final text = utf8.decode(bytes, allowMalformed: true);
      throw ApiError(
        response.statusCode,
        _extractErrorDetail(text, response.statusCode),
      );
    }

    final buffer = StringBuffer();
    await for (final chunk in response.stream.transform(utf8.decoder)) {
      for (final ev in parseSseFrames(chunk, buffer)) {
        yield ev;
      }
    }
    for (final ev in parseSseFrames('', buffer, flush: true)) {
      yield ev;
    }
  }
}
