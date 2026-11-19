import 'dart:io';
import 'dart:ui';

import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../data/models.dart';
import '../../data/services.dart';

/// Fetches a report through the authenticated backend and shares a local copy.
Future<void> shareChatReport(
  ExportService service,
  ConversationAttachment attachment, {
  required Rect origin,
  required bool Function() canShare,
}) async {
  final bytes = await service.downloadReport(attachment.downloadUrl ?? '');
  if (!canShare()) return;
  final dir = await getTemporaryDirectory();
  if (!canShare()) return;
  final tempDir = await dir.createTemp('cuzdan-report-');
  var shared = false;
  try {
    if (!canShare()) return;
    final rawName = (attachment.filename ?? 'rapor.docx')
        .split(RegExp(r'[/\\]'))
        .last;
    final safeName = rawName.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
    final filename = safeName.isEmpty || safeName == '.' || safeName == '..'
        ? 'rapor.docx'
        : safeName;
    final file = await File('${tempDir.path}/$filename').writeAsBytes(bytes);
    if (!canShare()) return;
    await Share.shareXFiles(
      [XFile(file.path)],
      text: attachment.title ?? 'Aylık Koç Raporu',
      sharePositionOrigin: origin,
    );
    // The receiving app may still need the file after the share sheet closes.
    shared = true;
  } finally {
    if (!shared) {
      try {
        await tempDir.delete(recursive: true);
      } catch (_) {
        // Temporary files can also be removed by the operating system.
      }
    }
  }
}
