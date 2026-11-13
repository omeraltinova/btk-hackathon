import 'dart:convert';
import 'dart:typed_data';

import 'package:cuzdan_kocu/core/models/json_readers.dart';

import 'voice_failure.dart';

// Raw Gemini Live WebSocket protocol, mirroring frontend/lib/live-voice.ts.
const String kCoachToolName = 'continue_coach_turn';
const int kLiveInputSampleRate = 16000;
const int kLiveOutputSampleRate = 24000;
const String kDefaultLiveVoice = 'Kore';
const String _kLiveEndpoint =
    'wss://generativelanguage.googleapis.com/ws/google.ai.generativelanguage.v1alpha.GenerativeService.BidiGenerateContentConstrained';

const String kLiveSystemPrompt =
    "Sen Cüzdan Koçu'nun gerçek zamanlı ses katmanısın.\n"
    '- Her kullanıcı turunda önce continue_coach_turn aracını çağır.\n'
    '- Kullanıcının söylediğini Türkçe, anlamı bozmadan "message" alanına yaz.\n'
    '- Finansal veri, hesaplama, tavsiye, hedef, rapor veya uygulama durumu hakkında kendi başına cevap verme.\n'
    '- Araçtan dönen "assistant_text" metnini doğal Türkçe ile seslendir; içerik ekleme, kapsam genişletme.\n'
    '- Araç bir onay istediğini söylerse bunu açıkça aktar; işlemi onaylanmış gibi sunma.\n'
    '- Kısa selamlaşmalar dahil tüm turları araç üzerinden geçir ki sohbet geçmişi korunabilsin.';

const String _kCoachFunctionDescription =
    "Current authenticated user's voice turn must be delegated to the existing scoped finance coach.";

const JsonMap _kCoachFunctionDeclaration = <String, dynamic>{
  'name': kCoachToolName,
  'description': _kCoachFunctionDescription,
  'parameters': <String, dynamic>{
    'type': 'OBJECT',
    'properties': <String, dynamic>{
      'message': <String, dynamic>{
        'type': 'STRING',
        'description': "The user's spoken Turkish message, preserving intent.",
      },
    },
    'required': <String>['message'],
  },
};

const JsonMap kLiveAudioStreamEndMessage = <String, dynamic>{
  'realtimeInput': <String, dynamic>{'audioStreamEnd': true},
};

/// `wss://…?access_token=<ephemeral token>`, the same URL shape the web client uses.
Uri liveSocketUri(String token) =>
    Uri.parse(_kLiveEndpoint).replace(queryParameters: <String, String>{'access_token': token});

JsonMap buildLiveSetupMessage({required String model, required String voiceName}) =>
    <String, dynamic>{
      'setup': <String, dynamic>{
        'model': 'models/$model',
        'generationConfig': <String, dynamic>{
          'responseModalities': <String>['AUDIO'],
          'speechConfig': <String, dynamic>{
            'voiceConfig': <String, dynamic>{
              'prebuiltVoiceConfig': <String, dynamic>{'voiceName': voiceName},
            },
          },
        },
        'inputAudioTranscription': <String, dynamic>{},
        'outputAudioTranscription': <String, dynamic>{},
        'systemInstruction': <String, dynamic>{
          'parts': <Map<String, dynamic>>[
            <String, dynamic>{'text': kLiveSystemPrompt},
          ],
        },
        'tools': <Map<String, dynamic>>[
          <String, dynamic>{
            'functionDeclarations': <Map<String, dynamic>>[_kCoachFunctionDeclaration],
          },
        ],
      },
    };

/// One chunk of 16 kHz mono PCM from the microphone.
JsonMap buildLiveAudioMessage(Uint8List pcm) => <String, dynamic>{
  'realtimeInput': <String, dynamic>{
    'audio': <String, dynamic>{
      'data': base64Encode(pcm),
      'mimeType': 'audio/pcm;rate=$kLiveInputSampleRate',
    },
  },
};

bool liveMessageInterrupted(JsonMap message) {
  final serverContent = readJsonMapOrNull(message, 'serverContent');
  return serverContent != null && readBool(serverContent, 'interrupted');
}

/// Decoded 24 kHz, 16-bit mono PCM chunks from `serverContent.modelTurn.parts`.
List<Uint8List> liveAudioChunks(JsonMap message) {
  final serverContent = readJsonMapOrNull(message, 'serverContent');
  final modelTurn = serverContent == null ? null : readJsonMapOrNull(serverContent, 'modelTurn');
  if (modelTurn == null) return const <Uint8List>[];
  final chunks = <Uint8List>[];
  for (final part in readJsonList(modelTurn, 'parts')) {
    final inline = readJsonMapOrNull(part, 'inlineData');
    final data = inline == null ? null : readStringOrNull(inline, 'data');
    if (data == null || data.isEmpty) continue;
    final bytes = _decodeBase64(data);
    if (bytes != null) chunks.add(bytes);
  }
  return chunks;
}

Uint8List? _decodeBase64(String data) {
  try {
    return base64Decode(data);
  } on FormatException {
    return null;
  }
}

class LiveFunctionCall {
  const LiveFunctionCall({required this.id, required this.name, required this.message});

  final String? id;
  final String name;
  final String? message;
}

List<LiveFunctionCall> liveFunctionCalls(JsonMap message) {
  final toolCall = readJsonMapOrNull(message, 'toolCall');
  if (toolCall == null) return const <LiveFunctionCall>[];
  return readJsonList(toolCall, 'functionCalls')
      .map((call) {
        final args = readJsonMapOrNull(call, 'args');
        return LiveFunctionCall(
          id: readStringOrNull(call, 'id'),
          name: readString(call, 'name', kCoachToolName),
          message: args == null ? null : readStringOrNull(args, 'message'),
        );
      })
      .toList(growable: false);
}

class LiveFunctionResult {
  const LiveFunctionResult({required this.id, required this.name, this.assistantText, this.error});

  final String? id;
  final String name;
  final String? assistantText;
  final String? error;

  JsonMap toJson() {
    final answer = assistantText;
    final response = answer != null
        ? <String, dynamic>{'assistant_text': answer}
        : <String, dynamic>{'error': error ?? kLiveAnswerFailed};
    return <String, dynamic>{'id': ?id, 'name': name, 'response': response};
  }
}

JsonMap buildToolResponseMessage(List<LiveFunctionResult> results) => <String, dynamic>{
  'toolResponse': <String, dynamic>{
    'functionResponses': results.map((result) => result.toJson()).toList(growable: false),
  },
};

/// Decodes one server frame. Returns null for anything that is not a JSON object.
JsonMap? decodeLiveFrame(String text) {
  try {
    final Object? decoded = jsonDecode(text);
    return decoded is Map<String, dynamic> ? decoded : null;
  } on FormatException {
    return null;
  }
}
