import 'package:cuzdan_kocu/core/api/api_exception.dart';

// Turkish copy copied from frontend/components/ChatStream.tsx and frontend/lib/tts.ts.
const String kSttFailure = 'Ses alınamadı, tekrar dener misin?';
const String kTtsFailure = 'Sesli okuma başlatılamadı.';
const String kTurnTtsFailure = 'Sesli yanıt başlatılamadı.';
const String kMicStartFailure = 'Mikrofon başlatılamadı.';
const String kLiveMessageUnclear = 'Kullanıcı mesajı anlaşılamadı.';
const String kLiveAnswerFailed = 'Koç yanıtı hazırlanamadı.';

/// Not shown to the user: a failed Live start falls back to the cascade silently.
const String kLiveStartFailure = 'Canlı sesli sohbet açılamadı.';

/// A voice-side failure whose Turkish message is safe to show.
class VoiceFailure implements Exception {
  const VoiceFailure(this.message);

  final String message;

  @override
  String toString() => 'VoiceFailure: $message';
}

/// The message to show for [error]. Backend and network errors keep their Turkish text.
String failureMessage(Object error, {required String fallback}) => switch (error) {
  ApiException(:final message) => message,
  VoiceFailure(:final message) => message,
  _ => fallback,
};
