import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:cuzdan_kocu/data/models.dart';
import 'package:cuzdan_kocu/data/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:cuzdan_kocu/data/api_client.dart';
import 'package:cuzdan_kocu/data/session.dart';
import 'package:flutter_test/flutter_test.dart';

const parent = AuthUser(
  id: 'p',
  email: 'p@example.com',
  name: 'Ayşe',
  role: 'parent',
  financeLevel: 'beginner',
  isDemo: false,
);
const child = AuthUser(
  id: 'c',
  email: 'c@example.com',
  name: 'Elif',
  role: 'child',
  financeLevel: 'child',
  isDemo: false,
);

class SwitchableSession extends SessionController {
  @override
  SessionState build() =>
      const SessionState(user: parent, token: 'parent-token', restoring: false);
  void switchToChild() => state = state.copyWith(
    activeProfileUser: child,
    activeProfileToken: 'child-token',
  );
}

class ReportApi extends ApiClient {
  ReportApi() : super(SessionController(), tokenOverride: 'token');
  String? requested;
  @override
  Future<Uint8List> getBytes(String path) async {
    requested = path;
    return Uint8List.fromList([1]);
  }
}

void main() {
  test(
    'list and JSON requests preserve payloads and the selected token',
    () async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      final requests = <String>[];
      final listener = server.listen((request) async {
        requests.add(
          '${request.headers.value('authorization')} ${request.headers.contentType?.mimeType}',
        );
        if (request.method == 'GET') {
          request.response.write(
            jsonEncode([
              {'id': 'one'},
            ]),
          );
        } else {
          final body = await utf8.decoder.bind(request).join();
          request.response.write(body);
        }
        await request.response.close();
      });
      final client = ApiClient(SessionController(), tokenOverride: 'parent');
      final url = 'http://${server.address.address}:${server.port}';
      try {
        final list = await client.get<List<dynamic>>('$url/list');
        expect(list.single['id'], 'one');
        final result = await client.post<Map<String, dynamic>>(
          '$url/write',
          body: {'name': 'Deniz'},
        );
        expect(result['name'], 'Deniz');
        expect(requests, [
          'Bearer parent null',
          'Bearer parent application/json',
        ]);
      } finally {
        await listener.cancel();
        await server.close(force: true);
      }
    },
  );
  test('each request keeps the profile selected when it began', () async {
    final container = ProviderContainer(
      overrides: [sessionProvider.overrideWith(SwitchableSession.new)],
    );
    final session =
        container.read(sessionProvider.notifier) as SwitchableSession;
    final api = ApiClient(session);
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final seen = <String, String?>{};
    final listener = server.listen((request) async {
      seen[request.uri.path] = request.headers.value('authorization');
      await request.drain<void>();
      request.response.write(jsonEncode({'ok': true}));
      await request.response.close();
    });
    final url = 'http://${server.address.address}:${server.port}';
    try {
      final requests = <Future<Object?>>[
        api.get<Map<String, dynamic>>('$url/get'),
        api.post<Map<String, dynamic>>('$url/post', body: {'x': 1}),
        api.uploadMultipart(
          '$url/upload',
          field: 'file',
          bytes: Uint8List.fromList([1]),
          filename: 'a.png',
          contentType: 'image/png',
        ),
        api.getBytes('$url/bytes'),
        api.getBytesWithBody('$url/speech', body: {'text': 'test'}),
      ];
      session.switchToChild();
      await Future.wait(requests);
      await api.get<Map<String, dynamic>>('$url/child');
      expect(seen.length, 6);
      for (final path in ['/get', '/post', '/upload', '/bytes', '/speech']) {
        expect(seen[path], 'Bearer parent-token', reason: path);
      }
      expect(seen['/child'], 'Bearer child-token');
    } finally {
      await listener.cancel();
      await server.close(force: true);
      container.dispose();
    }
  });
  test('reports can only be fetched through a backend report path', () async {
    final api = ReportApi();
    final service = ExportService(api);
    expect(await service.downloadReport('/api/reports/123-abcd/download'), [1]);
    expect(api.requested, '/api/reports/123-abcd/download');
    for (final invalid in [
      'https://evil.example/api/reports/123/download',
      '//evil.example/api/reports/123/download',
      '/api/reports/../secrets/download',
      '/api/reports/123/download?redirect=https://evil.example',
    ]) {
      expect(
        () => service.downloadReport(invalid),
        throwsA(isA<ApiException>()),
      );
    }
  });
}
