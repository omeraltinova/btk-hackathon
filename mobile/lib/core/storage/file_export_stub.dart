import 'dart:typed_data';

import 'package:share_plus/share_plus.dart';

Future<void> saveAndShareBytesImpl({
  required Uint8List bytes,
  required String filename,
  required String mimeType,
  String? subject,
}) async {
  final file = XFile.fromData(bytes, mimeType: mimeType, name: filename);
  await SharePlus.instance.share(
    ShareParams(
      files: [file],
      subject: subject ?? filename,
      downloadFallbackEnabled: true,
    ),
  );
}
