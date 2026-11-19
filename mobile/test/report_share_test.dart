import 'dart:async';
import 'dart:io';

import 'package:cuzdan_kocu/data/api_client.dart';
import 'package:cuzdan_kocu/data/models.dart';
import 'package:cuzdan_kocu/data/services.dart';
import 'package:cuzdan_kocu/data/session.dart';
import 'package:cuzdan_kocu/features/chat/chat_message.dart';
import 'package:cuzdan_kocu/features/chat/report_share.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const report = ConversationAttachment(
  type: 'report',
  downloadUrl: '/api/reports/123/download',
  filename: '../rapor.docx',
  title: 'Aylık rapor',
);

class DelayedReport extends ExportService {
  DelayedReport()
    : super(ApiClient(SessionController(), tokenOverride: 'unused'));
  final result = Completer<Uint8List>();
  @override
  Future<Uint8List> downloadReport(String url) => result.future;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const shareChannel = MethodChannel('dev.fluttercommunity.plus/share');
  const pathChannel = MethodChannel('plugins.flutter.io/path_provider');
  late Directory temp;
  Map<Object?, Object?>? shared;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('cuzdan-share-test-');
    shared = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathChannel, (call) async => temp.path);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(shareChannel, (call) async {
          shared = Map<Object?, Object?>.from(call.arguments as Map);
          return 'completed';
        });
  });
  tearDown(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathChannel, null);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(shareChannel, null);
    await temp.delete(recursive: true);
  });

  test('report share sends a safe local file and popover anchor', () async {
    final service = DelayedReport();
    final pending = shareChatReport(
      service,
      report,
      origin: const Rect.fromLTWH(20, 30, 40, 50),
      canShare: () => true,
    );
    service.result.complete(Uint8List.fromList([1, 2, 3]));
    await pending;
    expect(shared?['originX'], 20);
    expect(shared?['originY'], 30);
    expect(shared?['originWidth'], 40);
    expect(shared?['originHeight'], 50);
    final filePath = (shared?['paths'] as List).single as String;
    expect(filePath, startsWith(temp.path));
    expect(filePath, endsWith('/rapor.docx'));
    expect(await File(filePath).readAsBytes(), [1, 2, 3]);
  });

  test('report is not opened or written after its profile changes', () async {
    final service = DelayedReport();
    var active = true;
    final pending = shareChatReport(
      service,
      report,
      origin: const Rect.fromLTWH(20, 30, 40, 50),
      canShare: () => active,
    );
    active = false;
    service.result.complete(Uint8List.fromList([1, 2, 3]));
    await pending;
    expect(shared, isNull);
    expect(await temp.list().toList(), isEmpty);
  });

  test(
    'report file is removed if the profile changes during preparation',
    () async {
      final service = DelayedReport();
      var checks = 0;
      final pending = shareChatReport(
        service,
        report,
        origin: const Rect.fromLTWH(20, 30, 40, 50),
        canShare: () => ++checks < 4,
      );
      service.result.complete(Uint8List.fromList([1, 2, 3]));
      await pending;
      expect(checks, 4);
      expect(shared, isNull);
      expect(await temp.list().toList(), isEmpty);
    },
  );

  testWidgets('report button supplies its on-screen bounds', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 568);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    Rect? origin;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: ReportAttachmentCard(
              attachment: report,
              onDownload: (_, rect) async => origin = rect,
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('İndir'));
    await tester.pumpAndSettle();
    expect(origin, isNotNull);
    expect(origin!.width, greaterThan(0));
    expect(origin!.height, greaterThan(0));
    expect(
      (Offset.zero & const Size(320, 568)).contains(origin!.center),
      isTrue,
    );
    expect(tester.takeException(), isNull);
  });
}
