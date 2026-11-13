import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';

import 'package:cuzdan_kocu/core/api/api_client.dart';
import 'package:cuzdan_kocu/core/models/json_readers.dart';
import 'package:cuzdan_kocu/core/models/misc_models.dart';

import 'voice_failure.dart';

/// HTTP access for the voice feature: `POST /api/voice/session`, `POST /api/stt`
/// and `POST /api/tts`. All errors arrive as `ApiException` with Turkish text.
class VoiceRepository {
  const VoiceRepository(this._api);

  final ApiClient _api;

  Future<VoiceSessionResponse> createSession() async {
    final json = await _api.postJson('/api/voice/session');
    if (json is! Map<String, dynamic>) {
      throw const VoiceFailure(kLiveStartFailure);
    }
    return VoiceSessionResponse.fromJson(json);
  }

  /// Uploads one WAV clip and returns the trimmed transcript (empty when no speech).
  Future<String> transcribe(Uint8List wav) async {
    final file = http.MultipartFile.fromBytes(
      'audio',
      wav,
      filename: 'ses-kaydi.wav',
      contentType: MediaType('audio', 'wav'),
    );
    final json = await _api.postMultipart('/api/stt', files: <http.MultipartFile>[file]);
    if (json is! Map<String, dynamic>) {
      throw const VoiceFailure(kSttFailure);
    }
    return readString(json, 'text').trim();
  }

  /// Returns WAV bytes for one assistant message.
  Future<Uint8List> synthesize(String text) =>
      _api.postForBytes('/api/tts', body: <String, dynamic>{'text': text});
}
