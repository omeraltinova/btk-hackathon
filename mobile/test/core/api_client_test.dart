import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:cuzdan_kocu/core/api/api_client.dart';
import 'package:cuzdan_kocu/core/api/api_exception.dart';

ApiClient _client(
  http.Response Function(http.Request request) respond, {
  String? token = 'parent-token',
  void Function()? onUnauthorized,
  List<http.Request>? recorded,
}) {
  return ApiClient(
    baseUrl: 'http://api.test/',
    tokenProvider: ({required bool useActiveProfile}) async => token,
    onUnauthorized: onUnauthorized,
    httpClient: MockClient((request) async {
      recorded?.add(request);
      return respond(request);
    }),
  );
}

http.Response _json(Object body, int status) => http.Response(
  jsonEncode(body),
  status,
  headers: const <String, String>{'content-type': 'application/json; charset=utf-8'},
);

void main() {
  test('describes common failures in Turkish', () {
    expect(describeApiError(0, null), 'Sunucuya ulaşılamadı, internet bağlantını kontrol et.');
    expect(describeApiError(401, null), 'Oturum süresi dolmuş olabilir, tekrar giriş yap.');
    expect(describeApiError(403, ''), 'Bu işlem için yetkin yok.');
    expect(describeApiError(404, null), 'Aradığın şey bulunamadı.');
    expect(describeApiError(503, null), 'Sunucuda bir sorun çıktı, biraz sonra tekrar dener misin?');
    expect(describeApiError(400, 'Geçerli bir e-posta adresi girin.'),
        'Geçerli bir e-posta adresi girin.');
  });

  test('sends the bearer token and parses JSON', () async {
    final recorded = <http.Request>[];
    final client = _client(
      (request) => _json(<String, dynamic>{'name': 'Ayşe'}, 200),
      recorded: recorded,
    );
    final json = await client.getJson('/api/auth/me', query: <String, String>{'x': '1'});
    expect(json, <String, dynamic>{'name': 'Ayşe'});
    expect(recorded.single.url.toString(), 'http://api.test/api/auth/me?x=1');
    expect(recorded.single.headers['Authorization'], 'Bearer parent-token');
  });

  test('maps validation details to the Turkish message', () async {
    final client = _client(
      (request) => _json(<String, dynamic>{
        'detail': <Map<String, dynamic>>[
          <String, dynamic>{'msg': 'Value error, Doğum tarihi gelecekte olamaz.'},
        ],
      }, 422),
    );
    await expectLater(
      client.postJson('/api/family/children', body: <String, dynamic>{}),
      throwsA(
        isA<ApiException>()
            .having((error) => error.statusCode, 'statusCode', 422)
            .having((error) => error.message, 'message', 'Doğum tarihi gelecekte olamaz.'),
      ),
    );
  });

  test('notifies on 401 unless the call opts out', () async {
    var notified = 0;
    final client = _client(
      (request) => _json(<String, dynamic>{'detail': 'Geçersiz'}, 401),
      onUnauthorized: () => notified++,
    );
    await expectLater(client.getJson('/api/auth/me'), throwsA(isA<ApiException>()));
    expect(notified, 1);
    await expectLater(
      client.postJson('/api/auth/login', body: <String, dynamic>{}, notifyUnauthorized: false),
      throwsA(isA<ApiException>()),
    );
    expect(notified, 1);
  });

  test('returns null for 204 responses', () async {
    final client = _client((request) => http.Response('', 204));
    expect(await client.deleteJson('/api/memory/key'), isNull);
  });

  test('turns transport failures into a network ApiException', () async {
    final client = ApiClient(
      baseUrl: 'http://api.test',
      tokenProvider: ({required bool useActiveProfile}) async => null,
      httpClient: MockClient((request) async => throw http.ClientException('offline')),
    );
    await expectLater(
      client.getJson('/api/transactions'),
      throwsA(
        isA<ApiException>()
            .having((error) => error.isNetworkError, 'isNetworkError', isTrue)
            .having(
              (error) => error.message,
              'message',
              'Sunucuya ulaşılamadı, internet bağlantını kontrol et.',
            ),
      ),
    );
  });
}
