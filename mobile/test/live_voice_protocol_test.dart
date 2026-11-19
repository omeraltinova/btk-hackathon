import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:cuzdan_kocu/features/chat/live_voice.dart';
import 'package:flutter_test/flutter_test.dart';

class FakeInput implements LiveAudioInput {
  final audio = StreamController<Uint8List>.broadcast();
  final started = Completer<void>();
  Completer<Stream<Uint8List>>? startGate;
  bool disposed = false;
  @override
  Future<bool> hasPermission() async => true;
  @override
  Future<Stream<Uint8List>> start() {
    started.complete();
    return startGate?.future ?? Future.value(audio.stream);
  }

  @override
  Future<void> dispose() async {
    disposed = true;
  }
}

class FakeOutput implements LiveAudioOutput {
  final samples = <List<int>>[];
  final firstPlay = Completer<void>();
  Completer<void>? playing;
  int stops = 0;
  bool disposed = false;
  @override
  Future<void> setFilePath(String path) async {
    samples.add(await File(path).readAsBytes());
  }

  @override
  Future<void> play() async {
    if (!firstPlay.isCompleted) firstPlay.complete();
    playing = Completer<void>();
    await playing!.future;
  }

  @override
  Future<void> stop() async {
    stops++;
    if (playing != null && !playing!.isCompleted) playing!.complete();
  }

  @override
  Future<void> dispose() async {
    disposed = true;
  }
}

class Inbox {
  final _queue = Queue<Map<String, dynamic>>();
  Completer<Map<String, dynamic>>? _waiting;
  void add(dynamic data) {
    final value = jsonDecode(data as String) as Map<String, dynamic>;
    final waiting = _waiting;
    if (waiting != null) {
      _waiting = null;
      waiting.complete(value);
    } else {
      _queue.add(value);
    }
  }

  Future<Map<String, dynamic>> next() {
    if (_queue.isNotEmpty) return Future.value(_queue.removeFirst());
    return (_waiting = Completer<Map<String, dynamic>>()).future.timeout(
      const Duration(seconds: 3),
    );
  }
}

class LocalPeer {
  LocalPeer._(this.server, this.directory);
  final HttpServer server;
  final Directory directory;
  final connected = Completer<WebSocket>();
  final inbox = Inbox();
  static Future<LocalPeer> create() async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final directory = await Directory.systemTemp.createTemp('live-test-');
    final peer = LocalPeer._(server, directory);
    server.listen((request) async {
      final socket = await WebSocketTransformer.upgrade(request);
      peer.connected.complete(socket);
      socket.listen(peer.inbox.add);
    });
    return peer;
  }

  Future<WebSocket> connect(Uri target) {
    expect(target.scheme, 'wss');
    expect(target.queryParameters['access_token'], 'ephemeral');
    return WebSocket.connect('ws://127.0.0.1:${server.port}');
  }

  Future<void> dispose() async {
    if (connected.isCompleted) await (await connected.future).close();
    await server.close(force: true);
    await directory.delete(recursive: true);
  }
}

void main() {
  test(
    'live session exchanges audio and delegates tool calls, then interrupts playback',
    () async {
      final peer = await LocalPeer.create();
      final input = FakeInput();
      final output = FakeOutput();
      final delegated = <String>[];
      final session = LiveVoiceSession(
        token: 'ephemeral',
        model: 'model',
        voice: 'Kore',
        input: input,
        output: output,
        connect: peer.connect,
        temporaryDirectory: () async => peer.directory,
        delegate: (message) async {
          delegated.add(message);
          return 'Koç yanıtı';
        },
        onFailure: () => fail('unexpected failure'),
      );
      try {
        final startup = session.start();
        final socket = await peer.connected.future;
        final setup = await peer.inbox.next();
        expect((setup['setup'] as Map)['model'], 'models/model');
        socket.add(jsonEncode({'setupComplete': {}}));
        await startup;
        input.audio.add(Uint8List.fromList([1, 2]));
        final audio = (await peer.inbox.next())['realtimeInput']['audio'];
        expect(audio['data'], base64Encode([1, 2]));
        expect(audio['mimeType'], 'audio/pcm;rate=16000');
        session.setMuted(true);
        input.audio.add(Uint8List.fromList([3, 4]));
        await Future<void>.delayed(Duration.zero);
        session.setMuted(false);
        input.audio.add(Uint8List.fromList([5, 6]));
        expect(
          (await peer.inbox.next())['realtimeInput']['audio']['data'],
          base64Encode([5, 6]),
        );
        socket.add(
          jsonEncode({
            'toolCall': {
              'functionCalls': [
                {
                  'id': 'call',
                  'name': 'continue_coach_turn',
                  'args': {'message': '  Harcamam ne kadar?  '},
                },
              ],
            },
          }),
        );
        final result =
            (await peer.inbox.next())['toolResponse']['functionResponses']
                as List;
        expect(delegated, ['Harcamam ne kadar?']);
        expect(result.single['response']['assistant_text'], 'Koç yanıtı');
        socket.add(
          jsonEncode({
            'serverContent': {
              'modelTurn': {
                'parts': [
                  {
                    'inlineData': {
                      'data': base64Encode([10, 11, 12, 13]),
                    },
                  },
                ],
              },
            },
          }),
        );
        await output.firstPlay.future.timeout(const Duration(seconds: 3));
        expect(output.samples.single.sublist(44), [10, 11, 12, 13]);
        socket.add(
          jsonEncode({
            'serverContent': {'interrupted': true},
          }),
        );
        await Future<void>.delayed(const Duration(milliseconds: 50));
        expect(output.stops, 1);
        await session.close();
        expect(input.disposed, isTrue);
        expect(output.disposed, isTrue);
        expect(
          (await peer.inbox.next())['realtimeInput']['audioStreamEnd'],
          true,
        );
      } finally {
        await session.close();
        await input.audio.close();
        await peer.dispose();
      }
    },
  );

  test('connection loss after start reports failure once', () async {
    final peer = await LocalPeer.create();
    final input = FakeInput();
    final output = FakeOutput();
    final failed = Completer<void>();
    var failures = 0;
    final session = LiveVoiceSession(
      token: 'ephemeral',
      model: 'model',
      voice: 'Kore',
      input: input,
      output: output,
      connect: peer.connect,
      temporaryDirectory: () async => peer.directory,
      delegate: (_) async => '',
      onFailure: () {
        failures++;
        if (!failed.isCompleted) failed.complete();
      },
    );
    try {
      final startup = session.start();
      final socket = await peer.connected.future;
      await peer.inbox.next();
      socket.add(jsonEncode({'setupComplete': {}}));
      await startup;
      await socket.close();
      await failed.future.timeout(const Duration(seconds: 3));
      expect(failures, 1);
    } finally {
      await session.close();
      await input.audio.close();
      await peer.dispose();
    }
  });

  test('closing during microphone startup cancels the late stream', () async {
    final peer = await LocalPeer.create();
    final input = FakeInput()..startGate = Completer<Stream<Uint8List>>();
    final output = FakeOutput();
    var cancelled = false;
    final lateAudio = StreamController<Uint8List>(
      onCancel: () {
        cancelled = true;
      },
    );
    final session = LiveVoiceSession(
      token: 'ephemeral',
      model: 'model',
      voice: 'Kore',
      input: input,
      output: output,
      connect: peer.connect,
      temporaryDirectory: () async => peer.directory,
      delegate: (_) async => '',
      onFailure: () => fail('unexpected failure'),
    );
    try {
      final startup = session.start();
      final result = startup.then<Object?>(
        (_) => null,
        onError: (Object error) => error,
      );
      final socket = await peer.connected.future;
      await peer.inbox.next();
      socket.add(jsonEncode({'setupComplete': {}}));
      await input.started.future;
      await session.close();
      input.startGate!.complete(lateAudio.stream);
      expect(await result, isA<StateError>());
      expect(cancelled, isTrue);
      expect(input.disposed, isTrue);
      expect(output.disposed, isTrue);
    } finally {
      await session.close();
      await lateAudio.close();
      await input.audio.close();
      await peer.dispose();
    }
  });
  test(
    'invalid or failed coach calls return an error without inventing an answer',
    () async {
      final peer = await LocalPeer.create();
      final input = FakeInput();
      final output = FakeOutput();
      final delegated = <String>[];
      final session = LiveVoiceSession(
        token: 'ephemeral',
        model: 'model',
        voice: 'Kore',
        input: input,
        output: output,
        connect: peer.connect,
        temporaryDirectory: () async => peer.directory,
        delegate: (message) async {
          delegated.add(message);
          throw StateError('coach unavailable');
        },
        onFailure: () => fail('unexpected failure'),
      );
      try {
        final startup = session.start();
        final socket = await peer.connected.future;
        await peer.inbox.next();
        socket.add(jsonEncode({'setupComplete': {}}));
        await startup;
        socket.add(
          jsonEncode({
            'toolCall': {
              'functionCalls': [
                {
                  'id': 'a',
                  'name': 'unknown',
                  'args': {'message': 'test'},
                },
                {
                  'id': 'b',
                  'name': 'continue_coach_turn',
                  'args': {'message': '   '},
                },
                {
                  'id': 'c',
                  'name': 'continue_coach_turn',
                  'args': {'message': 'Merhaba'},
                },
              ],
            },
          }),
        );
        final responses =
            (await peer.inbox.next())['toolResponse']['functionResponses']
                as List;
        expect(delegated, ['Merhaba']);
        expect(responses.map((item) => item['response']['error']).toList(), [
          'Kullanıcı mesajı anlaşılamadı.',
          'Kullanıcı mesajı anlaşılamadı.',
          'Koç yanıtı hazırlanamadı.',
        ]);
      } finally {
        await session.close();
        await input.audio.close();
        await peer.dispose();
      }
    },
  );

  test(
    'setup rejection fails startup before capturing the microphone',
    () async {
      final peer = await LocalPeer.create();
      final input = FakeInput();
      final output = FakeOutput();
      var failures = 0;
      final session = LiveVoiceSession(
        token: 'ephemeral',
        model: 'model',
        voice: 'Kore',
        input: input,
        output: output,
        connect: peer.connect,
        temporaryDirectory: () async => peer.directory,
        delegate: (_) async => '',
        onFailure: () => failures++,
      );
      try {
        final startup = session.start();
        final result = startup.then<Object?>(
          (_) => null,
          onError: (Object error) => error,
        );
        final socket = await peer.connected.future;
        await peer.inbox.next();
        socket.add(
          jsonEncode({
            'error': {'message': 'rejected'},
          }),
        );
        expect(await result, isA<StateError>());
        expect(input.started.isCompleted, isFalse);
        expect(failures, 0);
      } finally {
        await session.close();
        await input.audio.close();
        await peer.dispose();
      }
    },
  );
}
