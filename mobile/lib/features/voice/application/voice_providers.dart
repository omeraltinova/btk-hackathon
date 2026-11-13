import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:record/record.dart';

import 'package:cuzdan_kocu/core/auth/auth_controller.dart';

import '../data/voice_repository.dart';

/// One recorder for the whole feature. The one-shot mic and the voice session never
/// record at the same time, because the UI disables one while the other runs.
final voiceRecorderProvider = Provider<AudioRecorder>((ref) {
  final recorder = AudioRecorder();
  ref.onDispose(recorder.dispose);
  return recorder;
});

final voiceRepositoryProvider = Provider<VoiceRepository>(
  (ref) => VoiceRepository(ref.watch(apiClientProvider)),
);
