import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/chat_models.dart';
import '../models/json_readers.dart';
import 'api_client.dart';
import 'api_exception.dart';

const String _chatStreamFailure = 'Koç akışı başlatılamadı, tekrar dener misin?';

/// Parses one SSE block (lines separated by `\n`, blocks by a blank line).
/// Returns null for blocks without a recognised `data:` payload.
ChatEvent? parseSseBlock(String block) {
  final dataLines = block
      .split('\n')
      .where((line) => line.startsWith('data:'))
      .map((line) => line.substring(5).trimLeft())
      .toList(growable: false);
  if (dataLines.isEmpty) return null;
  try {
    return parseChatEvent(jsonDecode(dataLines.join('\n')));
  } on FormatException {
    return null;
  }
}

/// Streams `POST /api/chat/stream` as typed [ChatEvent]s. Cancelling the
/// subscription closes the underlying HTTP connection.
class ChatStreamClient {
  ChatStreamClient({required String baseUrl, required this.tokenProvider})
    : _baseUrl = baseUrl.endsWith('/') ? baseUrl.substring(0, baseUrl.length - 1) : baseUrl;

  final String _baseUrl;
  final TokenProvider tokenProvider;

  Stream<ChatEvent> stream(ChatStreamRequest request) async* {
    final token = await tokenProvider(useActiveProfile: true);
    if (token == null || token.isEmpty) {
      throw const ApiException(401, 'Oturum bulunamadı, tekrar giriş yap.');
    }
    final client = http.Client();
    try {
      final httpRequest = http.Request('POST', Uri.parse('$_baseUrl/api/chat/stream'))
        ..headers['Accept'] = 'text/event-stream'
        ..headers['Authorization'] = 'Bearer $token'
        ..headers['Content-Type'] = 'application/json'
        ..body = jsonEncode(request.toJson());

      final http.StreamedResponse response;
      try {
        response = await client.send(httpRequest);
      } on Exception {
        throw const ApiException(0, 'Sunucuya ulaşılamadı, internet bağlantını kontrol et.');
      }

      if (response.statusCode < 200 || response.statusCode >= 300) {
        final body = await response.stream.bytesToString();
        throw ApiException(response.statusCode, _errorDetail(body) ?? _chatStreamFailure);
      }

      var buffer = '';
      await for (final chunk in response.stream.transform(utf8.decoder)) {
        buffer = '$buffer${chunk.replaceAll('\r\n', '\n')}';
        final blocks = buffer.split('\n\n');
        buffer = blocks.removeLast();
        for (final block in blocks) {
          final event = parseSseBlock(block);
          if (event != null) yield event;
        }
      }
      final trailing = parseSseBlock(buffer);
      if (trailing != null) yield trailing;
    } finally {
      client.close();
    }
  }

  static String? _errorDetail(String body) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map<String, dynamic>) {
        final detail = readStringOrNull(decoded, 'detail');
        if (detail != null && detail.trim().isNotEmpty) return detail;
      }
    } on FormatException {
      return null;
    }
    return null;
  }
}
