import 'dart:typed_data';

import 'file_export_stub.dart'
    if (dart.library.io) 'file_export_io.dart' as impl;

Future<void> saveAndShareBytes({
  required Uint8List bytes,
  required String filename,
  required String mimeType,
  String? subject,
}) {
  return impl.saveAndShareBytesImpl(
    bytes: bytes,
    filename: filename,
    mimeType: mimeType,
    subject: subject,
  );
}
