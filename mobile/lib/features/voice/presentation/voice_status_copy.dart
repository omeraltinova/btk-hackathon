import '../application/voice_session_machine.dart';

// Status copy from frontend/components/ChatStream.tsx (voiceStatusTitle / voiceStatusDescription).

String voiceStatusTitle(VoiceSessionState state) {
  if (state.mode == VoiceSessionMode.live) {
    return state.phase == VoicePhase.connecting ? 'Canlı hat kuruluyor' : 'Canlı ses hattı açık';
  }
  return switch (state.phase) {
    VoicePhase.connecting => 'Mikrofon hazırlanıyor',
    VoicePhase.listening =>
      state.capturingSpeech ? 'Seni dinliyorum' : 'Konuşmaya başlayabilirsin',
    VoicePhase.transcribing => 'Ses yazıya çevriliyor...',
    VoicePhase.thinking => 'Koç cevabı hazırlıyor',
    VoicePhase.speaking =>
      state.playbackStarted ? 'Yanıt sesli okunuyor' : 'Yanıt sese çevriliyor',
    VoicePhase.idle || VoicePhase.paused || VoicePhase.closed => 'Konuşmaya başlayabilirsin',
  };
}

String voiceStatusDescription(VoiceSessionState state) {
  if (state.mode == VoiceSessionMode.live) {
    return 'Gemini Live sadece ses hattı; finans cevabı yine güvenli koç akışından geliyor.';
  }
  if (state.userPaused) {
    return 'Mikrofon kapalı. Hazır olduğunda tekrar açıp konuşmaya devam edebilirsin.';
  }
  return switch (state.phase) {
    VoicePhase.listening when state.capturingSpeech =>
      'Cümleni bitirdiğinde otomatik göndereceğim; tekrar tuşa basmana gerek yok.',
    VoicePhase.thinking => 'Ses metne çevrildi, mevcut sohbet koçu yanıtı hazırlıyor.',
    VoicePhase.speaking when !state.playbackStarted =>
      'Koçun cevabı hazır; şimdi sesli yanıt hazırlanıyor.',
    VoicePhase.speaking => 'Yanıt bitince mikrofon yeniden dinlemeye dönecek.',
    _ => 'Bu panel açıkken konuşmayı algılar, bırakınca gönderir ve yanıtı sesli okur.',
  };
}
