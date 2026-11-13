import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

import 'package:cuzdan_kocu/features/chat/application/chat_controller.dart';

import '../data/pcm_wav.dart';
import '../data/voice_failure.dart';
import 'voice_providers.dart';
import 'voice_replies_controller.dart';

const RecordConfig _kMicConfig = RecordConfig(
  encoder: AudioEncoder.wav,
  sampleRate: kVoiceSampleRate,
  numChannels: 1,
  noiseSuppress: true,
);

enum VoiceMicPhase { idle, recording, transcribing }

final voiceMicProvider = NotifierProvider<VoiceMicController, VoiceMicPhase>(
  VoiceMicController.new,
);

/// The one-shot microphone: press to record a WAV clip, press again to transcribe it
/// (`POST /api/stt`) and send the transcript through the chat. Failures throw
/// [VoiceFailure] so the widget can show the Turkish message as a toast.
class VoiceMicController extends Notifier<VoiceMicPhase> {
  String? _path;

  @override
  VoiceMicPhase build() => VoiceMicPhase.idle;

  Future<void> toggle() async {
    switch (state) {
      case VoiceMicPhase.idle:
        await _start();
      case VoiceMicPhase.recording:
        await _stopAndSend();
      case VoiceMicPhase.transcribing:
        return;
    }
  }

  Future<void> _start() async {
    final recorder = ref.read(voiceRecorderProvider);
    try {
      if (!await recorder.hasPermission()) throw const VoiceFailure(kMicStartFailure);
      final directory = await getTemporaryDirectory();
      final path = '${directory.path}/ses-kaydi-${DateTime.now().millisecondsSinceEpoch}.wav';
      await recorder.start(_kMicConfig, path: path);
      _path = path;
      state = VoiceMicPhase.recording;
    } on VoiceFailure {
      rethrow;
    } catch (_) {
      throw const VoiceFailure(kMicStartFailure);
    }
  }

  Future<void> _stopAndSend() async {
    state = VoiceMicPhase.transcribing;
    final String text;
    try {
      text = await _transcribeRecording();
    } finally {
      state = VoiceMicPhase.idle;
    }
    await ref
        .read(chatControllerProvider.notifier)
        .send(text, readAloud: ref.read(voiceRepliesProvider));
  }

  Future<String> _transcribeRecording() async {
    final path = await ref.read(voiceRecorderProvider).stop() ?? _path;
    _path = null;
    if (path == null) throw const VoiceFailure(kSttFailure);
    final file = File(path);
    try {
      final wav = await file.readAsBytes();
      if (wav.isEmpty) throw const VoiceFailure(kSttFailure);
      final text = await ref.read(voiceRepositoryProvider).transcribe(wav);
      if (text.isEmpty) throw const VoiceFailure(kSttFailure);
      return text;
    } catch (error) {
      throw VoiceFailure(failureMessage(error, fallback: kSttFailure));
    } finally {
      await file.delete().catchError((Object _) => file);
    }
  }
}
