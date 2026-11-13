import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

const int _maxReceiptBytes = 5 * 1024 * 1024;
const String _typeFailure = 'Sohbete yalnızca JPG, PNG veya WEBP fişi ekleyebilirsin.';
const String _sizeFailure = 'Fiş dosyası en fazla 5 MB olmalı.';
const String _readFailure = 'Fiş görseli okunamadı.';

/// A receipt photo ready for `POST /api/chat/stream`. The base64 body lives only
/// in the request; it is never shown, stored in history or logged.
class ChatReceiptDraft {
  const ChatReceiptDraft({required this.filename, required this.contentType, required this.base64});

  final String filename;
  final String contentType;
  final String base64;
}

/// Outcome of picking a receipt: a draft, a Turkish error, or neither when the
/// user cancelled the picker.
class ChatReceiptPick {
  const ChatReceiptPick._({this.receipt, this.error});

  const ChatReceiptPick.picked(ChatReceiptDraft receipt) : this._(receipt: receipt);

  const ChatReceiptPick.failed(String message) : this._(error: message);

  const ChatReceiptPick.cancelled() : this._();

  final ChatReceiptDraft? receipt;
  final String? error;
}

/// Camera or gallery on phones (a short sheet); the gallery directly elsewhere.
/// Null when the user dismisses the sheet.
Future<ImageSource?> chooseChatReceiptSource(BuildContext context) {
  final isPhone =
      defaultTargetPlatform == TargetPlatform.android ||
      defaultTargetPlatform == TargetPlatform.iOS;
  if (!isPhone) return Future<ImageSource?>.value(ImageSource.gallery);
  return showModalBottomSheet<ImageSource>(
    context: context,
    builder: (sheetContext) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          ListTile(
            leading: const Icon(Icons.photo_library_outlined),
            title: const Text('Galeriden seç'),
            onTap: () => Navigator.of(sheetContext).pop(ImageSource.gallery),
          ),
          ListTile(
            leading: const Icon(Icons.photo_camera_outlined),
            title: const Text('Fotoğraf çek'),
            onTap: () => Navigator.of(sheetContext).pop(ImageSource.camera),
          ),
        ],
      ),
    ),
  );
}

/// Opens the picker and validates the result as the web does: JPG, PNG or WEBP,
/// at most 5 MB. Photos are scaled down on pick so uploads stay small.
Future<ChatReceiptPick> pickChatReceipt(ImageSource source) async {
  XFile? file;
  try {
    file = await ImagePicker().pickImage(
      source: source,
      maxWidth: 2048,
      maxHeight: 2048,
      imageQuality: 88,
    );
  } on Object {
    return const ChatReceiptPick.failed(_readFailure);
  }
  if (file == null) return const ChatReceiptPick.cancelled();
  final contentType = _contentTypeOf(file);
  if (contentType == null) return const ChatReceiptPick.failed(_typeFailure);
  final Uint8List bytes;
  try {
    bytes = await file.readAsBytes();
  } on Object {
    return const ChatReceiptPick.failed(_readFailure);
  }
  if (bytes.length > _maxReceiptBytes) return const ChatReceiptPick.failed(_sizeFailure);
  return ChatReceiptPick.picked(
    ChatReceiptDraft(filename: file.name, contentType: contentType, base64: base64Encode(bytes)),
  );
}

/// The MIME type from the picker, or from the file extension when the platform
/// leaves it empty. Anything else is refused.
String? _contentTypeOf(XFile file) {
  final mime = file.mimeType?.toLowerCase();
  if (mime == 'image/jpeg' || mime == 'image/png' || mime == 'image/webp') return mime;
  final name = file.name.toLowerCase();
  if (name.endsWith('.jpg') || name.endsWith('.jpeg')) return 'image/jpeg';
  if (name.endsWith('.png')) return 'image/png';
  if (name.endsWith('.webp')) return 'image/webp';
  return null;
}
