import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

class ApiException implements Exception {
  const ApiException(this.status, this.detail);
  final int status;
  final String detail;
  @override
  String toString() => detail;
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

class ApiClient {
  ApiClient({required this.baseUrl, required this.tokenProvider});
  final String baseUrl;
  final Future<String?> Function() tokenProvider;

  String _url(String path) => path.startsWith('http') ? path : '$baseUrl$path';

  Future<Map<String, dynamic>> getJson(String path, {String? tokenOverride}) async {
    final token = tokenOverride ?? await tokenProvider();
    final headers = <String, String>{'Accept': 'application/json'};
    if (token != null) headers['Authorization'] = 'Bearer $token';
    final resp = await http.get(Uri.parse(_url(path)), headers: headers);
    final parsed = _parseJsonRaw(resp);
    if (parsed is Map) return parsed.cast<String, dynamic>();
    if (parsed is List) return {'_list': parsed};
    return {};
  }

  Future<dynamic> sendJson(String path, String method, Map<String, dynamic> body, {String? tokenOverride}) async {
    final token = tokenOverride ?? await tokenProvider();
    final headers = <String, String>{'Accept': 'application/json', 'Content-Type': 'application/json'};
    if (token != null) headers['Authorization'] = 'Bearer $token';
    final req = http.Request(method, Uri.parse(_url(path)));
    req.headers.addAll(headers);
    req.body = jsonEncode(body);
    final streamed = await req.send();
    final resp = await http.Response.fromStream(streamed);
    if (method == 'DELETE' && resp.statusCode == 204) return null;
    return _parseJson(resp);
  }

  Future<dynamic> deleteJson(String path, {String? tokenOverride}) async {
    return sendJson(path, 'DELETE', {}, tokenOverride: tokenOverride);
  }

  Future<List<dynamic>> getList(String path, {String? tokenOverride}) async {
    final token = tokenOverride ?? await tokenProvider();
    final headers = <String, String>{'Accept': 'application/json'};
    if (token != null) headers['Authorization'] = 'Bearer $token';
    final resp = await http.get(Uri.parse(_url(path)), headers: headers);
    final parsed = _parseJsonRaw(resp);
    if (parsed is List) return parsed;
    if (parsed is Map && parsed['items'] is List) return (parsed['items'] as List);
    if (parsed is Map && parsed['_list'] is List) return (parsed['_list'] as List);
    return [];
  }

  Future<File> uploadFile(String path, File file, String filename, {required String fieldName}) async {
    final token = await tokenProvider();
    final uri = Uri.parse(_url(path));
    final req = http.MultipartRequest('POST', uri);
    if (token != null) req.headers['Authorization'] = 'Bearer $token';
    req.files.add(await http.MultipartFile.fromPath(fieldName, file.path, filename: filename));
    final streamed = await req.send();
    final resp = await http.Response.fromStream(streamed);
    if (!resp.ok) throw ApiException(resp.statusCode, _extractDetail(resp.body));
    return File(file.path);
  }

  Future<ReceiptCandidateUploadResult> uploadReceipt(File file) async {
    final token = await tokenProvider();
    final uri = Uri.parse(_url('/api/receipts/upload'));
    final req = http.MultipartRequest('POST', uri);
    if (token != null) req.headers['Authorization'] = 'Bearer $token';
    final name = file.path.split('/').last;
    req.files.add(await http.MultipartFile.fromPath('file', file.path, filename: name));
    final streamed = await req.send();
    final resp = await http.Response.fromStream(streamed);
    if (!resp.ok) throw ApiException(resp.statusCode, _extractDetail(resp.body));
    final decoded = jsonDecode(resp.body) as Map<String, dynamic>;
    return ReceiptCandidateUploadResult.fromJson(decoded);
  }

  Future<List<int>> downloadBytes(String path, {String? tokenOverride}) async {
    final token = tokenOverride ?? await tokenProvider();
    final headers = <String, String>{'Accept': 'application/octet-stream'};
    if (token != null) headers['Authorization'] = 'Bearer $token';
    final resp = await http.get(Uri.parse(_url(path)), headers: headers);
    if (!resp.ok) throw ApiException(resp.statusCode, _extractDetail(resp.body));
    return resp.bodyBytes;
  }

  Stream<ChatStreamEvent> streamChat(Map<String, dynamic> payload) async* {
    final token = await tokenProvider();
    await for (final event in _streamChatEvents(payload, token)) {
      yield event;
    }
  }

  Stream<ChatStreamEvent> _streamChatEvents(Map<String, dynamic> payload, String? token) async* {
    final uri = Uri.parse(_url('/api/chat/stream'));
    final headers = <String, String>{'Content-Type': 'application/json', 'Accept': 'text/event-stream'};
    if (token != null) headers['Authorization'] = 'Bearer $token';
    final client = http.Client();
    try {
      final req = http.Request('POST', uri);
      req.headers.addAll(headers);
      req.body = jsonEncode(payload);
      final streamed = await client.send(req);
      if (streamed.statusCode != 200) {
        final body = await streamed.stream.bytesToString();
        throw ApiException(streamed.statusCode, _extractDetail(body));
      }
      await for (final chunk in streamed.stream.transform(utf8.decoder)) {
        _eventBuffer += chunk;
        while (true) {
          final idx = _eventBuffer.indexOf('\n\n');
          if (idx == -1) break;
          final block = _eventBuffer.substring(0, idx);
          _eventBuffer = _eventBuffer.substring(idx + 2);
          final parsed = _parseSseBlock(block);
          if (parsed != null) yield parsed;
        }
      }
    } finally {
      client.close();
    }
  }

  String _eventBuffer = '';

  ChatStreamEvent? _parseSseBlock(String block) {
    String? eventName;
    String data = '';
    for (final line in block.split('\n')) {
      if (line.startsWith('event:')) eventName = line.substring(6).trim();
      if (line.startsWith('data:')) data += line.substring(5).trim();
    }
    if (data.isEmpty || data == '[DONE]') return null;
    try {
      final json = jsonDecode(data) as Map<String, dynamic>;
      return ChatStreamEvent(type: eventName ?? json['type']?.toString() ?? 'unknown', json: json);
    } catch (_) {
      return null;
    }
  }

  Map<String, dynamic> _parseJson(http.Response resp) {
    final parsed = _parseJsonRaw(resp);
    if (parsed is Map) return parsed.cast<String, dynamic>();
    if (parsed is List) return {'_list': parsed};
    return {};
  }

  Object? _parseJsonRaw(http.Response resp) {
    if (resp.statusCode == 204) return null;
    final body = resp.body;
    Object? decoded;
    try {
      decoded = body.isEmpty ? null : jsonDecode(body);
    } catch (_) {
      decoded = null;
    }
    if (!resp.ok) {
      String? detail;
      if (decoded is Map && decoded['detail'] != null) detail = decoded['detail'].toString();
      throw ApiException(resp.statusCode, _describeError(resp.statusCode, detail));
    }
    return decoded;
  }

  Future<String> transcribeAudio(File file) async {
    final token = await tokenProvider();
    final uri = Uri.parse(_url('/api/stt'));
    final req = http.MultipartRequest('POST', uri);
    if (token != null) req.headers['Authorization'] = 'Bearer $token';
    req.files.add(await http.MultipartFile.fromPath('audio', file.path, filename: file.path.split('/').last));
    final streamed = await req.send();
    final resp = await http.Response.fromStream(streamed);
    if (!resp.ok) throw ApiException(resp.statusCode, _extractDetail(resp.body));
    try {
      final decoded = jsonDecode(resp.body) as Map<String, dynamic>;
      return decoded['text']?.toString() ?? '';
    } catch (_) {
      return resp.body;
    }
  }

  Future<List<int>> ttsBytes(String text) async {
    final token = await tokenProvider();
    final headers = <String, String>{'Accept': 'audio/*', 'Content-Type': 'application/json'};
    if (token != null) headers['Authorization'] = 'Bearer $token';
    final resp = await http.post(Uri.parse(_url('/api/tts')), headers: headers, body: jsonEncode({'text': text}));
    if (!resp.ok) throw ApiException(resp.statusCode, _extractDetail(resp.body));
    return resp.bodyBytes;
  }

  String _extractDetail(String body) {
    try {
      final d = jsonDecode(body);
      if (d is Map && d['detail'] != null) return _describeError(0, d['detail'].toString());
    } catch (_) {}
    return _describeError(0, body.trim().isEmpty ? null : body);
  }
}

extension on http.Response {
  bool get ok => statusCode >= 200 && statusCode < 300;
}

class ReceiptCandidateUploadResult {
  const ReceiptCandidateUploadResult({required this.raw});
  final Map<String, dynamic> raw;
  factory ReceiptCandidateUploadResult.fromJson(Map<String, dynamic> j) => ReceiptCandidateUploadResult(raw: j);
}

class ChatStreamEvent {
  const ChatStreamEvent({required this.type, required this.json});
  final String type;
  final Map<String, dynamic> json;
  String get conversationId => json['conversation_id']?.toString() ?? '';
  String get delta => json['content']?.toString() ?? '';
  String get toolName => json['tool_name']?.toString() ?? '';
  Map<String, dynamic> get input => (json['input'] as Map?)?.cast<String, dynamic>() ?? {};
  Map<String, dynamic> get result => (json['result'] as Map?)?.cast<String, dynamic>() ?? {};
  String get imageUrl => json['image_url']?.toString() ?? '';
  String get altText => json['alt_text']?.toString() ?? '';
  String get approvalId => json['approval_id']?.toString() ?? '';
  String get actionLabel => json['action_label']?.toString() ?? '';
  String get summary => json['summary']?.toString() ?? '';
}
