import 'dart:math' as math;
import 'dart:typed_data';

/// Wraps raw little-endian 16-bit PCM bytes into a standard 44-byte RIFF WAV container.
Uint8List wrapPcm16AsWav(
  Uint8List pcmBytes, {
  int sampleRate = 16000,
  int channels = 1,
}) {
  final byteRate = sampleRate * channels * 2;
  final blockAlign = channels * 2;
  final dataLength = pcmBytes.length;
  final header = ByteData(44);

  // RIFF chunk descriptor
  header.setUint8(0, 0x52); // R
  header.setUint8(1, 0x49); // I
  header.setUint8(2, 0x46); // F
  header.setUint8(3, 0x46); // F
  header.setUint32(4, 36 + dataLength, Endian.little);
  header.setUint8(8, 0x57); // W
  header.setUint8(9, 0x41); // A
  header.setUint8(10, 0x56); // V
  header.setUint8(11, 0x45); // E

  // fmt sub-chunk
  header.setUint8(12, 0x66); // f
  header.setUint8(13, 0x6D); // m
  header.setUint8(14, 0x74); // t
  header.setUint8(15, 0x20); // space
  header.setUint32(16, 16, Endian.little); // PCM subchunk size
  header.setUint16(20, 1, Endian.little); // PCM format = 1
  header.setUint16(22, channels, Endian.little);
  header.setUint32(24, sampleRate, Endian.little);
  header.setUint32(28, byteRate, Endian.little);
  header.setUint16(32, blockAlign, Endian.little);
  header.setUint16(34, 16, Endian.little); // bits per sample

  // data sub-chunk
  header.setUint8(36, 0x64); // d
  header.setUint8(37, 0x61); // a
  header.setUint8(38, 0x74); // t
  header.setUint8(39, 0x61); // a
  header.setUint32(40, dataLength, Endian.little);

  final out = Uint8List(44 + dataLength);
  out.setRange(0, 44, header.buffer.asUint8List());
  out.setRange(44, 44 + dataLength, pcmBytes);
  return out;
}

/// Computes normalized RMS [0.0..1.0] from little-endian PCM16 mono samples.
double computePcm16Rms(Uint8List pcmBytes) {
  final sampleCount = pcmBytes.length ~/ 2;
  if (sampleCount == 0) return 0;
  final data = ByteData.sublistView(pcmBytes);
  var sumSquares = 0.0;
  for (var i = 0; i < sampleCount; i++) {
    final normalized = data.getInt16(i * 2, Endian.little) / 32768.0;
    sumSquares += normalized * normalized;
  }
  return math.sqrt(sumSquares / sampleCount);
}

/// Strips markdown & image/report markup into clean Turkish speech text
/// matching `frontend/lib/tts.ts`.
String prepareTtsText(String raw) {
  var cleaned = raw
      .replaceAll(RegExp(r'!\[[^\]]*]\([^)]+\)'), ' ')
      .replaceAllMapped(RegExp(r'\[([^\]]+)]\([^)]+\)'), (m) => m.group(1) ?? '')
      .replaceAll(RegExp(r'```[\s\S]*?```'), ' ')
      .replaceAll('`', '')
      .replaceAll(RegExp(r'^#{1,6}\s+', multiLine: true), '')
      .replaceAll(RegExp(r'[*_~]'), '')
      .replaceAll(RegExp(r'\s*₺'), ' Türk lirası')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();

  if (cleaned.length > 3600) {
    cleaned = '${cleaned.substring(0, 3597)}...';
  }
  return cleaned;
}
