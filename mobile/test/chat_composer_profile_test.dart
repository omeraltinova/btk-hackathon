import 'dart:async';
import 'dart:typed_data';

import 'package:cuzdan_kocu/data/api_client.dart';
import 'package:cuzdan_kocu/data/models.dart';
import 'package:cuzdan_kocu/data/services.dart';
import 'package:cuzdan_kocu/data/session.dart';
import 'package:cuzdan_kocu/features/chat/chat_page.dart';
import 'package:cuzdan_kocu/features/chat/stt_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';

import 'chat_flow_test.dart' as fake;
import 'receipt_flow_test.dart' as receipt;

class FakeRecorder extends SttService {
  Completer<void>? startup;
  int starts = 0;
  int cancels = 0;
  int fallbacks = 0;
  String? fallback;
  @override
  Future<void> startRecording() async {
    starts++;
    await startup?.future;
  }

  @override
  Future<void> cancelRecording() async {
    cancels++;
  }

  @override
  Future<SttRecording?> stopRecording() async => SttRecording(
    bytes: Uint8List(3000),
    filename: 'ses.m4a',
    contentType: 'audio/mp4',
  );
  @override
  Future<String?> recognizeOnDevice() async {
    fallbacks++;
    return fallback;
  }
}

class FakeVoice extends VoiceService {
  FakeVoice() : super(ApiClient(SessionController(), tokenOverride: 'unused'));
  final pending = Completer<SttResponse>();
  @override
  Future<SttResponse> transcribe(
    Uint8List bytes,
    String filename,
    String contentType,
  ) => pending.future;
}

ProviderContainer setup({FakeVoice? voice}) => ProviderContainer(
  overrides: [
    sessionProvider.overrideWith(fake.ChatSession.new),
    conversationServiceProvider.overrideWithValue(fake.FakeConversations()),
    if (voice != null) voiceServiceProvider.overrideWithValue(voice),
  ],
);
Widget app(
  ProviderContainer container, {
  FakeRecorder? recorder,
  Future<XFile?> Function(ImageSource)? picker,
}) => UncontrolledProviderScope(
  container: container,
  child: MaterialApp(
    home: Scaffold(
      body: ChatPage(recorder: recorder, pickImage: picker),
    ),
  ),
);

void main() {
  testWidgets('profile change closes the receipt source sheet', (tester) async {
    final container = setup();
    addTearDown(container.dispose);
    var picks = 0;
    await tester.pumpWidget(
      app(
        container,
        picker: (_) async {
          picks++;
          return null;
        },
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Fiş ekle'));
    await tester.pumpAndSettle();
    expect(find.text('Galeriden seç'), findsOneWidget);
    (container.read(sessionProvider.notifier) as fake.ChatSession)
        .switchChild();
    await tester.pumpAndSettle();
    expect(find.text('Galeriden seç'), findsNothing);
    expect(picks, 0);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('late gallery selection is not attached to the next profile', (
    tester,
  ) async {
    final container = setup();
    addTearDown(container.dispose);
    final image = Completer<XFile?>();
    await tester.pumpWidget(app(container, picker: (_) => image.future));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Fiş ekle'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Galeriden seç'));
    await tester.pumpAndSettle();
    (container.read(sessionProvider.notifier) as fake.ChatSession)
        .switchChild();
    await tester.pump();
    image.complete(receipt.TestImage());
    await tester.pumpAndSettle();
    expect(find.text('fis.png'), findsNothing);
    expect(find.text('Bu fişi analiz eder misin?'), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'late microphone start is cancelled before a new composer starts',
    (tester) async {
      final first = FakeRecorder()..startup = Completer<void>();
      final container = setup();
      addTearDown(container.dispose);
      await tester.pumpWidget(app(container, recorder: first));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Sesli yaz'));
      await tester.pump();
      expect(first.starts, 1);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpWidget(app(container, recorder: first));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Sesli yaz'));
      await tester.pump();
      expect(first.starts, 1);
      first.startup!.complete();
      await tester.pump();
      await tester.pump();
      expect(first.cancels, 1);
      expect(first.starts, 2);
      expect(find.byTooltip('Ses kaydını durdur'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      await tester.pump();
      await tester.pump();
      expect(first.cancels, 2);
    },
  );

  testWidgets('profile change cancels an active microphone recording', (
    tester,
  ) async {
    final recorder = FakeRecorder();
    final container = setup();
    addTearDown(container.dispose);
    await tester.pumpWidget(app(container, recorder: recorder));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Sesli yaz'));
    await tester.pump();
    await tester.pump();
    expect(find.byTooltip('Ses kaydını durdur'), findsOneWidget);
    (container.read(sessionProvider.notifier) as fake.ChatSession)
        .switchChild();
    await tester.pump();
    await tester.pump();
    expect(recorder.cancels, 1);
    expect(find.byTooltip('Ses kaydını durdur'), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('transcript from prior profile is ignored', (tester) async {
    final recorder = FakeRecorder();
    final voice = FakeVoice();
    final container = setup(voice: voice);
    addTearDown(container.dispose);
    await tester.pumpWidget(app(container, recorder: recorder));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Sesli yaz'));
    await tester.pump();
    await tester.pump();
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Ses kaydını durdur'));
    await tester.pump();
    expect(find.text('Ses yazıya çevriliyor...'), findsOneWidget);
    (container.read(sessionProvider.notifier) as fake.ChatSession)
        .switchChild();
    await tester.pump();
    voice.pending.complete(const SttResponse(text: 'Eski profilin sesi'));
    await tester.pumpAndSettle();
    expect(find.text('Eski profilin sesi'), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('empty provider transcript falls back to device recognition', (
    tester,
  ) async {
    final recorder = FakeRecorder()..fallback = 'Merhaba koç';
    final voice = FakeVoice();
    final container = setup(voice: voice);
    addTearDown(container.dispose);
    await tester.pumpWidget(app(container, recorder: recorder));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Sesli yaz'));
    await tester.pump();
    await tester.pump();
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Ses kaydını durdur'));
    await tester.pump();
    voice.pending.complete(const SttResponse(text: ''));
    await tester.pumpAndSettle();
    expect(recorder.fallbacks, 1);
    expect(find.text('Merhaba koç'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
