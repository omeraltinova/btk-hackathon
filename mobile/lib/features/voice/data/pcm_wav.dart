import 'dart:math' as math;
import 'dart:typed_data';

/// Sample rate of every microphone clip (cascade STT and Gemini Live input).
const int kVoiceSampleRate = 16000;

/// Root-mean-square level of little-endian 16-bit mono PCM, normalised to 0..1.
double pcm16Rms(Uint8List pcm) {
  final sampleCount = pcm.lengthInBytes ~/ 2;
  if (sampleCount == 0) return 0;
  final samples = ByteData.sublistView(pcm);
  var sumSquares = 0.0;
  for (var index = 0; index < sampleCount; index++) {
    final sample = samples.getInt16(index * 2, Endian.little) / 32768;
    sumSquares += sample * sample;
  }
  return math.sqrt(sumSquares / sampleCount);
}

/// Wraps raw 16-bit mono PCM in a 44-byte RIFF/WAVE header.
Uint8List pcm16ToWav(Uint8List pcm, {int sampleRate = kVoiceSampleRate}) {
  const headerLength = 44;
  const channels = 1;
  const bitsPerSample = 16;
  final dataLength = pcm.lengthInBytes;
  final wav = Uint8List(headerLength + dataLength);
  final header = ByteData.sublistView(wav);
  _writeAscii(wav, 0, 'RIFF');
  header.setUint32(4, 36 + dataLength, Endian.little);
  _writeAscii(wav, 8, 'WAVE');
  _writeAscii(wav, 12, 'fmt ');
  header.setUint32(16, 16, Endian.little);
  header.setUint16(20, 1, Endian.little);
  header.setUint16(22, channels, Endian.little);
  header.setUint32(24, sampleRate, Endian.little);
  header.setUint32(28, sampleRate * channels * bitsPerSample ~/ 8, Endian.little);
  header.setUint16(32, channels * bitsPerSample ~/ 8, Endian.little);
  header.setUint16(34, bitsPerSample, Endian.little);
  _writeAscii(wav, 36, 'data');
  header.setUint32(40, dataLength, Endian.little);
  wav.setRange(headerLength, headerLength + dataLength, pcm);
  return wav;
}

void _writeAscii(Uint8List target, int offset, String text) {
  for (var index = 0; index < text.length; index++) {
    target[offset + index] = text.codeUnitAt(index);
  }
}
