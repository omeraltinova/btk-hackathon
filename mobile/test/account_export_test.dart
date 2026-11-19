import 'dart:typed_data';
import 'package:cuzdan_kocu/data/api_client.dart';
import 'package:cuzdan_kocu/data/models.dart';
import 'package:cuzdan_kocu/data/services.dart';
import 'package:cuzdan_kocu/data/session.dart';
import 'package:cuzdan_kocu/features/account/account_page.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

const user = AuthUser(
  id: 'user',
  email: 'p@example.com',
  name: 'Ayşe',
  role: 'parent',
  financeLevel: 'beginner',
  isDemo: false,
);

class TestSession extends SessionController {
  @override
  SessionState build() =>
      const SessionState(user: user, token: 'token', restoring: false);
}

class FakeExport extends ExportService {
  FakeExport() : super(ApiClient(SessionController(), tokenOverride: 'unused'));
  @override
  Future<Uint8List> downloadAllZip() async =>
      Uint8List.fromList([0x50, 0x4b, 1, 2]);
}

class FakePicker extends FilePicker {
  FakePicker(this.result);
  final String? result;
  Uint8List? savedBytes;
  String? savedName;
  @override
  Future<String?> saveFile({
    String? dialogTitle,
    String? fileName,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Uint8List? bytes,
    bool lockParentWindow = false,
  }) async {
    savedBytes = bytes;
    savedName = fileName;
    return result;
  }
}

void main() {
  for (final result in [null, '/chosen/archive.zip']) {
    testWidgets(
      'export ${result == null ? 'cancellation' : 'save'} is reported correctly',
      (tester) async {
          final picker = FakePicker(result);
        FilePicker.platform = picker;
          await tester.pumpWidget(
          ProviderScope(
            overrides: [
              sessionProvider.overrideWith(TestSession.new),
              exportServiceProvider.overrideWithValue(FakeExport()),
            ],
            child: const MaterialApp(home: Scaffold(body: AccountPage())),
          ),
        );
        await tester.scrollUntilVisible(find.text('Verilerimi indir (ZIP)'), 300, scrollable: find.byType(Scrollable).first);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Verilerimi indir (ZIP)'));
        await tester.pump();
        expect(picker.savedBytes, [0x50, 0x4b, 1, 2]);
        expect(
          picker.savedName,
          matches(RegExp(r'^cuzdan-kocu-verim-\d{8}\.zip$')),
        );
        expect(
          find.text('Verilerin indirildi.'),
          result == null ? findsNothing : findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      },
    );
  }
}
