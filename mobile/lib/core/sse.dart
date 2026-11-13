/// SSE client for `POST /api/chat/stream`.
///
/// Mirrors `frontend/lib/sse.ts`: POST with `Accept: text/event-stream`,
/// buffer split on `\n\n` blocks, join `data:` lines, parse JSON and dispatch
/// on the JSON `type` field (the `event:` line is ignored, same as web).
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/config.dart';

class ChatStreamException implements Exception {
  final String message;
  ChatStreamException(this.message);

  @override
  String toString() => message;
}

class SseClient {
  final String token;
  HttpClient? _client;

  SseClient(this.token);

  /// Streams the chat conversation. Events are emitted as decoded JSON maps.
  /// Completes when the stream ends; throws [ChatStreamException] with a
  /// Turkish message on transport/HTTP errors. Cancel the returned stream
  /// subscription to abort.
  Stream<Map<String, dynamic>> stream(
    Uri uri,
    Map<String, dynamic> body,
  ) async* {
    _client = HttpClient();
    try {
      final request = await _client!.postUrl(uri);
      request.headers.set('Accept', 'text/event-stream');
      request.headers.set('Content-Type', 'application/json');
      request.headers.set('Authorization', 'Bearer $token');
      request.headers.set('Cache-Control', 'no-store');
      final encoded = utf8.encode(jsonEncode(body));
      request.headers.contentLength = encoded.length;
      request.add(encoded);

      final response = await request.close();
      if (response.statusCode < 200 || response.statusCode >= 300) {
        final text = await response.transform(utf8.decoder).join();
        String? detail;
        try {
          final decoded = jsonDecode(text);
          if (decoded is Map<String, dynamic> && decoded['detail'] is String) {
            detail = decoded['detail'] as String;
          }
        } catch (_) {}
        throw ChatStreamException(
            detail ?? 'Koç akışı başlatılamadı, tekrar dener misin?');
      }

      var buffer = '';
      await for (final chunk in response.transform(utf8.decoder)) {
        buffer += chunk;
        while (true) {
          final idx = buffer.indexOf('\n\n');
          if (idx < 0) break;
          final block = buffer.substring(0, idx);
          buffer = buffer.substring(idx + 2);
          final event = _parseBlock(block);
          if (event != null) yield event;
        }
      }
      // Parse any leftover buffer after the stream ends (web parity).
      final event = _parseBlock(buffer);
      if (event != null) yield event;
    } on SocketException {
      throw ChatStreamException(
          'Sunucuya ulaşılamadı, internet bağlantını kontrol et.');
    } on HandshakeException {
      throw ChatStreamException(
          'Sunucuya ulaşılamadı, internet bağlantını kontrol et.');
    } finally {
      _client?.close();
      _client = null;
    }
  }

  /// Aborts the in-flight request (user pressed stop / new conversation).
  void abort() {
    try {
      _client?.close(force: true);
    } catch (_) {}
    _client = null;
  }

  Map<String, dynamic>? _parseBlock(String block) {
    final dataLines = <String>[];
    for (final line in block.split('\n')) {
      if (line.startsWith('data:')) {
        dataLines.add(line.substring(5).trim());
      }
    }
    if (dataLines.isEmpty) return null;
    try {
      final decoded = jsonDecode(dataLines.join('\n'));
      if (decoded is Map<String, dynamic> &&
          decoded['type'] is String) {
        return decoded;
      }
      return null;
    } catch (_) {
      return null;
    }
  }
}

/// Chat stream request body — mobile counterpart of `ChatStreamRequest`.
Map<String, dynamic> chatStreamRequestBody({
  required String message,
  String? conversationId,
  String? receiptImageBase64,
  String? receiptFilename,
  String? receiptContentType,
  String? approvalId,
  String? approvalDecision,
}) =>
    {
      'message': message,
      'conversation_id': conversationId,
      'receipt_image_base64': receiptImageBase64,
      'receipt_filename': receiptFilename,
      'receipt_content_type': receiptContentType,
      'approval_id': approvalId,
      'approval_decision': approvalDecision,
    };

Uri chatStreamUri() => Uri.parse('$apiBaseUrl/api/chat/stream');

final sseClientProvider = Provider<SseClient>(
    (ref) => throw UnimplementedError('created per-request with token'));
