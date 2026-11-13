import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

class ApiError implements Exception {
  const ApiError(this.status, this.detail);

  final int status;
  final String detail;

  @override
  String toString() => detail;
}

class ChatStreamEvent {
  const ChatStreamEvent({
    required this.type,
    this.conversationId,
    this.toolName,
    this.input,
    this.result,
    this.imageUrl,
    this.altText,
    this.approvalId,
    this.actionLabel,
    this.summary,
    this.details,
    this.content,
    this.messageId,
  });

  final String type;
  final String? conversationId;
  final String? toolName;
  final Map<String, dynamic>? input;
  final Map<String, dynamic>? result;
  final String? imageUrl;
  final String? altText;
  final String? approvalId;
  final String? actionLabel;
  final String? summary;
  final List<String>? details;
  final String? content;
  final String? messageId;
}

class ApiClient {
  ApiClient({
    http.Client? httpClient,
    String? baseUrl,
  })  : _client = httpClient ?? http.Client(),
        _baseUrl = baseUrl ?? defaultBaseUrl();

  final http.Client _client;
  String _baseUrl;
  String? _authToken;
  String? _activeProfileToken;

  static String defaultBaseUrl() {
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2:8000';
    }
    return 'http://localhost:8000';
  }

  String get baseUrl => _baseUrl;

  void setBaseUrl(String url) {
    final trimmed = url.trim().replaceAll(RegExp(r'/+$'), '');
    if (trimmed.isNotEmpty) {
      _baseUrl = trimmed;
    }
  }

  void setTokens({String? authToken, String? activeProfileToken}) {
    _authToken = authToken;
    _activeProfileToken = activeProfileToken;
  }

  String? resolveToken({bool useActiveProfile = true}) {
    if (useActiveProfile &&
        _activeProfileToken != null &&
        _activeProfileToken!.isNotEmpty) {
      return _activeProfileToken;
    }
    return _authToken;
  }

  String resolveUrl(String path) {
    if (path.startsWith('http://') || path.startsWith('https://')) {
      return path;
    }
    final normalizedPath = path.startsWith('/') ? path : '/$path';
    return '$_baseUrl$normalizedPath';
  }

  static String extractErrorMessage(dynamic payload, int status) {
    if (payload is Map<String, dynamic>) {
      final detail = payload['detail'];
      if (detail is String && detail.trim().isNotEmpty) {
        return detail;
      }
      if (detail is List) {
        final messages = detail
            .whereType<Map<String, dynamic>>()
            .map((item) => item['msg']?.toString() ?? '')
            .where((msg) => msg.isNotEmpty)
            .toList();
        if (messages.isNotEmpty) {
          return messages.join(' ');
        }
      }
    }
    if (status == 401) {
      return 'Oturum doğrulanamadı, tekrar giriş yapar mısın?';
    }
    if (status == 403) {
      return 'Bu işlem için yetkin yok.';
    }
    return 'Bir sorun oluştu, biraz sonra tekrar dener misin?';
  }

  Map<String, String> _buildHeaders({
    bool useActiveProfile = true,
    bool jsonContent = true,
    Map<String, String>? extra,
  }) {
    final headers = <String, String>{};
    if (jsonContent) {
      headers['Content-Type'] = 'application/json';
    }
    final token = resolveToken(useActiveProfile: useActiveProfile);
    if (token != null && token.isNotEmpty) {
      headers['Authorization'] = 'Bearer $token';
    }
    if (extra != null) {
      headers.addAll(extra);
    }
    return headers;
  }

  Future<dynamic> requestJson(
    String path, {
    String method = 'GET',
    Object? body,
    bool useActiveProfile = true,
  }) async {
    final uri = Uri.parse(resolveUrl(path));
    final headers = _buildHeaders(
      useActiveProfile: useActiveProfile,
      jsonContent: body != null,
    );
    final encodedBody = body != null ? jsonEncode(body) : null;

    http.Response response;
    try {
      switch (method.toUpperCase()) {
        case 'POST':
          response =
              await _client.post(uri, headers: headers, body: encodedBody);
          break;
        case 'PATCH':
          response =
              await _client.patch(uri, headers: headers, body: encodedBody);
          break;
        case 'PUT':
          response =
              await _client.put(uri, headers: headers, body: encodedBody);
          break;
        case 'DELETE':
          response =
              await _client.delete(uri, headers: headers, body: encodedBody);
          break;
        default:
          response = await _client.get(uri, headers: headers);
      }
    } catch (_) {
      throw const ApiError(
        0,
        'Sunucuya bağlanılamadı. Bağlantıyı ve sunucu adresini kontrol eder misin?',
      );
    }

    dynamic decoded;
    if (response.bodyBytes.isNotEmpty) {
      final text = utf8.decode(response.bodyBytes, allowMalformed: true);
      if (text.trim().isNotEmpty) {
        try {
          decoded = jsonDecode(text);
        } catch (_) {
          decoded = null;
        }
      }
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw ApiError(
        response.statusCode,
        extractErrorMessage(decoded, response.statusCode),
      );
    }

    return decoded;
  }

  Future<Uint8List> downloadBytes(
    String path, {
    String method = 'GET',
    Object? body,
    bool useActiveProfile = true,
  }) async {
    final uri = Uri.parse(resolveUrl(path));
    final headers = _buildHeaders(
      useActiveProfile: useActiveProfile,
      jsonContent: body != null,
    );
    final encodedBody = body != null ? jsonEncode(body) : null;

    http.Response response;
    try {
      if (method.toUpperCase() == 'POST') {
        response =
            await _client.post(uri, headers: headers, body: encodedBody);
      } else {
        response = await _client.get(uri, headers: headers);
      }
    } catch (_) {
      throw const ApiError(0, 'Dosya indirilemedi, bağlantıyı kontrol et.');
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      dynamic decoded;
      try {
        decoded = jsonDecode(
          utf8.decode(response.bodyBytes, allowMalformed: true),
        );
      } catch (_) {
        decoded = null;
      }
      throw ApiError(
        response.statusCode,
        extractErrorMessage(decoded, response.statusCode),
      );
    }

    return response.bodyBytes;
  }

  Future<Map<String, dynamic>> uploadMultipartFile(
    String path, {
    required String fieldName,
    required Uint8List bytes,
    required String filename,
    required String mimeType,
    bool useActiveProfile = true,
  }) async {
    final uri = Uri.parse(resolveUrl(path));
    final request = http.MultipartRequest('POST', uri);
    final token = resolveToken(useActiveProfile: useActiveProfile);
    if (token != null && token.isNotEmpty) {
      request.headers['Authorization'] = 'Bearer $token';
    }
    final parts = mimeType.split('/');
    final contentType = parts.length == 2
        ? http.MediaType(parts[0], parts[1])
        : http.MediaType('application', 'octet-stream');

    request.files.add(
      http.MultipartFile.fromBytes(
        fieldName,
        bytes,
        filename: filename,
        contentType: contentType,
      ),
    );

    http.StreamedResponse streamed;
    try {
      streamed = await _client.send(request);
    } catch (_) {
      throw const ApiError(0, 'Dosya yüklenemedi, bağlantıyı kontrol et.');
    }

    final responseBytes = await streamed.stream.toBytes();
    final text = utf8.decode(responseBytes, allowMalformed: true);
    dynamic decoded;
    if (text.trim().isNotEmpty) {
      try {
        decoded = jsonDecode(text);
      } catch (_) {
        decoded = null;
      }
    }

    if (streamed.statusCode < 200 || streamed.statusCode >= 300) {
      throw ApiError(
        streamed.statusCode,
        extractErrorMessage(decoded, streamed.statusCode),
      );
    }

    if (decoded is Map<String, dynamic>) {
      return decoded;
    }
    return const <String, dynamic>{};
  }

  Stream<ChatStreamEvent> streamChat({
    required String message,
    String? conversationId,
    String? receiptImageBase64,
    String? receiptFilename,
    String? receiptContentType,
    String? approvalId,
    String? approvalDecision,
  }) async* {
    final uri = Uri.parse(resolveUrl('/api/chat/stream'));
    final request = http.Request('POST', uri);
    request.headers.addAll(
      _buildHeaders(
        useActiveProfile: true,
        jsonContent: true,
        extra: const <String, String>{'Accept': 'text/event-stream'},
      ),
    );
    request.body = jsonEncode(<String, dynamic>{
      'message': message,
      'conversation_id': conversationId,
      'receipt_image_base64': receiptImageBase64,
      'receipt_filename': receiptFilename,
      'receipt_content_type': receiptContentType,
      'approval_id': approvalId,
      'approval_decision': approvalDecision,
    });

    http.StreamedResponse response;
    try {
      response = await _client.send(request);
    } catch (_) {
      throw const ApiError(
        0,
        'Koç akışı başlatılamadı, bağlantıyı kontrol eder misin?',
      );
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      final errBytes = await response.stream.toBytes();
      dynamic decoded;
      try {
        decoded = jsonDecode(utf8.decode(errBytes, allowMalformed: true));
      } catch (_) {
        decoded = null;
      }
      throw ApiError(
        response.statusCode,
        extractErrorMessage(decoded, response.statusCode),
      );
    }

    var buffer = '';
    await for (final chunk
        in response.stream.transform(utf8.decoder)) {
      buffer += chunk.replaceAll('\r\n', '\n');
      var boundary = buffer.indexOf('\n\n');
      while (boundary != -1) {
        final rawEvent = buffer.substring(0, boundary).trim();
        buffer = buffer.substring(boundary + 2);
        if (rawEvent.isNotEmpty) {
          final parsed = _parseSseFrame(rawEvent);
          if (parsed != null) {
            yield parsed;
          }
        }
        boundary = buffer.indexOf('\n\n');
      }
    }
  }

  ChatStreamEvent? _parseSseFrame(String rawFrame) {
    var eventName = 'message';
    final dataLines = <String>[];

    for (final line in rawFrame.split('\n')) {
      if (line.startsWith('event:')) {
        eventName = line.substring(6).trim();
      } else if (line.startsWith('data:')) {
        dataLines.add(line.substring(5).trim());
      }
    }

    if (dataLines.isEmpty) return null;
    dynamic decoded;
    try {
      decoded = jsonDecode(dataLines.join('\n'));
    } catch (_) {
      return null;
    }
    if (decoded is! Map<String, dynamic>) return null;

    switch (eventName) {
      case 'message_start':
        final convId = decoded['conversation_id']?.toString();
        if (convId == null) return null;
        return ChatStreamEvent(type: 'message_start', conversationId: convId);
      case 'tool_call':
        final toolName = decoded['tool_name']?.toString();
        if (toolName == null) return null;
        final rawInput = decoded['input'];
        return ChatStreamEvent(
          type: 'tool_call',
          toolName: toolName,
          input: rawInput is Map<String, dynamic>
              ? rawInput
              : const <String, dynamic>{},
        );
      case 'tool_result':
        final toolName = decoded['tool_name']?.toString();
        if (toolName == null) return null;
        final rawResult = decoded['result'];
        return ChatStreamEvent(
          type: 'tool_result',
          toolName: toolName,
          result: rawResult is Map<String, dynamic>
              ? rawResult
              : const <String, dynamic>{},
        );
      case 'image':
        final imageUrl = decoded['image_url']?.toString();
        if (imageUrl == null) return null;
        return ChatStreamEvent(
          type: 'image',
          imageUrl: imageUrl,
          altText: decoded['alt_text']?.toString() ?? 'Finans kavramı görseli',
        );
      case 'approval_required':
        final approvalId = decoded['approval_id']?.toString();
        final toolName = decoded['tool_name']?.toString();
        if (approvalId == null || toolName == null) return null;
        final rawDetails = decoded['details'];
        final rawInput = decoded['input'];
        return ChatStreamEvent(
          type: 'approval_required',
          approvalId: approvalId,
          toolName: toolName,
          actionLabel: decoded['action_label']?.toString() ?? 'İşlem onayı',
          summary: decoded['summary']?.toString() ?? 'Bu işlem onay gerektiriyor.',
          details: rawDetails is List
              ? rawDetails.map((e) => e.toString()).toList()
              : const <String>[],
          input: rawInput is Map<String, dynamic>
              ? rawInput
              : const <String, dynamic>{},
        );
      case 'delta':
        return ChatStreamEvent(
          type: 'delta',
          content: decoded['content']?.toString() ?? '',
        );
      case 'done':
        return ChatStreamEvent(
          type: 'done',
          messageId: decoded['message_id']?.toString() ?? '',
        );
      default:
        return null;
    }
  }
}
