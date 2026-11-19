import 'dart:convert';
import 'dart:typed_data';

import 'package:cuzdan_kocu/features/chat/live_voice.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('live setup requires the authenticated coach tool', () {
    final setup = liveSetup('test-model', 'Kore')['setup'] as Map;
    expect(setup['model'], 'models/test-model');
    final tools = setup['tools'] as List;
    final function = (tools.single['functionDeclarations'] as List).single;
    expect(function['name'], 'continue_coach_turn');
    expect(function['parameters']['required'], ['message']);
    expect(
      jsonEncode(setup),
      contains('Her kullanıcı turunda önce'),
    );
  });

  test('PCM output is wrapped as 24 kHz mono 16 bit WAV', () {
    final wav = livePcmToWav(Uint8List.fromList([1, 2, 3, 4]));
    final header = ByteData.sublistView(wav);
    expect(ascii.decode(wav.sublist(0, 4)), 'RIFF');
    expect(header.getUint32(4, Endian.little), 40);
    expect(header.getUint16(22, Endian.little), 1);
    expect(header.getUint32(24, Endian.little), 24000);
    expect(header.getUint16(34, Endian.little), 16);
    expect(header.getUint32(40, Endian.little), 4);
    expect(wav.sublist(44), [1, 2, 3, 4]);
  });
}
