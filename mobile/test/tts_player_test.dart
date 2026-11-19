import 'dart:async';
import 'dart:typed_data';

import 'package:cuzdan_kocu/features/chat/tts_player.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'stopping during synthesis prevents a late audio result from playing',
    () async {
      final player = TtsPlayer();
      final audio = Completer<Uint8List>();
      final started = Completer<void>();
      final playing = player.play(
        'Bir gecikmiş yanıt',
        fetch: (_) {
          started.complete();
          return audio.future;
        },
      );
      await started.future;
      await player.stop();
      audio.complete(Uint8List.fromList([0, 1]));
      await playing;
      expect(player.isPlaying.value, isFalse);
    },
  );
  test(
    'stopping during synthesis prevents late failure from starting fallback',
    () async {
      final player = TtsPlayer();
      final audio = Completer<Uint8List>();
      final started = Completer<void>();
      final playing = player.play(
        'Bir başka gecikmiş yanıt',
        fetch: (_) {
          started.complete();
          return audio.future;
        },
      );
      await started.future;
      await player.stop();
      audio.completeError(StateError('provider failed'));
      await playing;
      expect(player.isPlaying.value, isFalse);
    },
  );
}
