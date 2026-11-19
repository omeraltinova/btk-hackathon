import 'dart:async';
import 'dart:typed_data';

import 'package:cuzdan_kocu/features/chat/stt_service.dart';
import 'package:cuzdan_kocu/features/chat/voice_panel.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class FakeRecorder extends SttService {
  final levels = StreamController<double>.broadcast();
  int cancels = 0;
  int stops = 0;
  int fallbacks = 0;
  String? deviceText;
  @override
  Stream<double> get amplitudeStream => levels.stream;
  @override
  Future<void> cancelRecording() async {
    cancels++;
  }

  @override
  Future<SttRecording?> stopRecording() async {
    stops++;
    return SttRecording(
      bytes: Uint8List(5000),
      filename: 'voice.m4a',
      contentType: 'audio/mp4',
    );
  }

  @override
  Future<String?> recognizeOnDevice() async {
    fallbacks++;
    return deviceText;
  }
}

Future<void> speech(
  WidgetTester tester,
  FakeRecorder recorder,
  DateTime Function(Duration) advance,
) async {
  recorder.levels.add(-20);
  await tester.pump();
  advance(const Duration(milliseconds: 200));
  recorder.levels.add(-20);
  await tester.pump();
  advance(const Duration(milliseconds: 1100));
  recorder.levels.add(-80);
  await tester.pump();
  await tester.pump();
}

void main() {
  testWidgets('approval request is spoken before listening resumes', (
    tester,
  ) async {
    final recorder = FakeRecorder();
    addTearDown(recorder.levels.close);
    var now = DateTime(2026);
    var approval = false;
    var starts = 0;
    final spoken = <String>[];
    final reply = Completer<({bool ok, String assistantText})>();
    late StateSetter update;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) {
              update = setState;
              return VoicePanel(
                recorder: recorder,
                clock: () => now,
                startListening: () async {
                  starts++;
                  return true;
                },
                transcribe: (_, __, ___) async => 'Bir hedef oluştur',
                sendTurn: (_) => reply.future,
                speak: (text) async {
                  spoken.add(text);
                },
                onClose: () {},
                approvalPending: approval,
              );
            },
          ),
        ),
      ),
    );
    await tester.pump();
    await speech(tester, recorder, (duration) => now = now.add(duration));
    expect(recorder.stops, 1);
    update(() => approval = true);
    await tester.pump();
    reply.complete((
      ok: true,
      assistantText: 'Bu hedefi oluşturmamı onaylıyor musun?',
    ));
    await tester.pump();
    await tester.pump();
    expect(spoken, ['Bu hedefi oluşturmamı onaylıyor musun?']);
    expect(find.text('Onayını bekliyorum'), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
    expect(starts, 1);
    update(() => approval = false);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump();
    expect(starts, 2);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('pausing during microphone startup cancels a late start', (
    tester,
  ) async {
    final recorder = FakeRecorder();
    addTearDown(recorder.levels.close);
    final startup = Completer<bool>();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: VoicePanel(
            recorder: recorder,
            startListening: () => startup.future,
            transcribe: (_, __, ___) async => '',
            sendTurn: (_) async => (ok: false, assistantText: ''),
            speak: (_) async {},
            onClose: () {},
            approvalPending: false,
          ),
        ),
      ),
    );
    await tester.tap(find.text('Mikrofonu kapat'));
    await tester.pump();
    final before = recorder.cancels;
    startup.complete(true);
    await tester.pump();
    await tester.pump();
    expect(recorder.cancels, greaterThan(before));
    expect(find.text('Mikrofonu aç'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'stopping a pending response resumes and ignores its late answer',
    (tester) async {
      final recorder = FakeRecorder();
      addTearDown(recorder.levels.close);
      var now = DateTime(2026);
      var starts = 0;
      var stopped = 0;
      final spoken = <String>[];
      final reply = Completer<({bool ok, String assistantText})>();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: VoicePanel(
              recorder: recorder,
              clock: () => now,
              startListening: () async {
                starts++;
                return true;
              },
              transcribe: (_, __, ___) async => 'Merhaba',
              sendTurn: (_) => reply.future,
              speak: (text) async {
                spoken.add(text);
              },
              onStopEverything: () => stopped++,
              onClose: () {},
              approvalPending: false,
            ),
          ),
        ),
      );
      await tester.pump();
      await speech(tester, recorder, (duration) => now = now.add(duration));
      await tester.tap(find.text('Yanıtı durdur'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump();
      expect(stopped, 1);
      expect(starts, 2);
      reply.complete((ok: true, assistantText: 'Eski yanıt'));
      await tester.pump();
      await tester.pump();
      expect(spoken, isEmpty);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('empty provider transcript uses device fallback', (tester) async {
    final recorder = FakeRecorder()..deviceText = 'Cihazdan gelen söz';
    addTearDown(recorder.levels.close);
    var now = DateTime(2026);
    final sent = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: VoicePanel(
            recorder: recorder,
            clock: () => now,
            startListening: () async => true,
            transcribe: (_, __, ___) async => '',
            sendTurn: (text) async {
              sent.add(text);
              return (ok: true, assistantText: 'Merhaba');
            },
            speak: (_) async {},
            onClose: () {},
            approvalPending: false,
          ),
        ),
      ),
    );
    await tester.pump();
    await speech(tester, recorder, (duration) => now = now.add(duration));
    await tester.pump();
    expect(recorder.fallbacks, 1);
    expect(sent, ['Cihazdan gelen söz']);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });
  for (final size in [const Size(320, 568), const Size(568, 320)]) {
    testWidgets('voice controls fit the phone viewport at $size', (
      tester,
    ) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final recorder = FakeRecorder();
      addTearDown(recorder.levels.close);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: VoicePanel(
                recorder: recorder,
                startListening: () async => true,
                transcribe: (_, __, ___) async => '',
                sendTurn: (_) async => (ok: false, assistantText: ''),
                speak: (_) async {},
                onClose: () {},
                approvalPending: false,
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('Mikrofonu kapat'), findsOneWidget);
      expect(find.text('Yanıtı durdur'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }
}
