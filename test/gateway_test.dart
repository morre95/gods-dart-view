import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gods_dart_view/data/gateway.dart';

import 'flight_fixture.dart';
import 'replay_fixture.dart';

void main() {
  final token = 'a' * 32;
  test('a configured service port must be in range', () async {
    for (final port in [-1, 0, 65536]) {
      await expectLater(
        fetchLocalReplay(token, port: port),
        throwsFormatException,
      );
    }
  });
  test(
    'uses the authorization header only and never retries a refused request',
    () async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => server.close(force: true));
      var calls = 0;
      server.listen((request) {
        expect(request.uri.toString(), isNot(contains(token)));
        expect(request.headers.value('authorization'), 'Bearer $token');
        final response = request.response;
        response.statusCode = [401, 403, 429][calls++];
        response.headers.set('retry-after', '30');
        response.write('sensitive provider detail');
        response.close();
      });
      for (final status in [401, 403, 429]) {
        await expectLater(
          fetchLocalReplay(token, port: server.port),
          throwsA(
            isA<ServiceRefused>()
                .having((e) => e.status, 'status', status)
                .having(
                  (e) => e.retrySeconds,
                  'delay',
                  status == 429 ? 30 : null,
                )
                .having(
                  (e) => e.toString(),
                  'redaction',
                  isNot(contains('sensitive')),
                ),
          ),
        );
      }
      await expectLater(
        fetchLocalReplay('invalid', port: server.port),
        throwsFormatException,
      );
      expect(calls, 3);
    },
  );

  test(
    'requests the bounded Pacific replay and preserves its positions',
    () async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => server.close(force: true));
      final data = replayFixture();
      server.listen((request) {
        expect(request.method, 'GET');
        expect(request.uri.path, '/v1/aircraft');
        expect(request.uri.queryParameters, {
          'provider': 'fixture',
          'west': '160',
          'south': '40',
          'east': '-160',
          'north': '60',
          'limit': '9',
        });
        request.response.headers.contentType = ContentType.json;
        request.response.write(jsonEncode(data));
        request.response.close();
      });
      final result = await fetchLocalReplay(token, port: server.port);
      expect(result.rows, data['rows']);
      expect(result.revision, 1);
      expect(result.timestamp, DateTime.utc(2026, 1, 1, 2));
      expect(result.fetched.isUtc, isTrue);
    },
  );

  test('rejects redirects and oversized replies', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    var count = 0;
    server.listen((request) {
      final res = request.response;
      res.headers.contentType = ContentType.json;
      if (count++ == 0) {
        res.statusCode = 302;
        res.headers.set('location', '/redirect');
      } else {
        res.write('${' ' * 4097}${jsonEncode(replayFixture())}');
      }
      res.close();
    });
    await expectLater(
      fetchLocalReplay(token, port: server.port),
      throwsA(isA<HttpException>()),
    );
    expect(count, 1);
    await expectLater(
      fetchLocalReplay(token, port: server.port),
      throwsFormatException,
    );
  });

  test(
    'does not present partial, incompatible or observed data as this replay',
    () {
      for (final change in [
        {'version': 2},
        {'source': 'other'},
        {'id': 'fixture:GDV01'},
        {'type': 'observed'},
        {'timestamp': 0},
        {'revision': -1},
        {'truncated': true},
        {
          'extent': [-160, 40, 160, 60],
        },
        {'rows': []},
        {
          'rows': List.filled(10, [0, 0, 0, 0]),
        },
      ]) {
        expect(
          () => ReplaySnapshot.parse({...replayFixture(), ...change}),
          throwsFormatException,
        );
      }
    },
  );

  test(
    'requires nine ordered fixes within the extent and at the declared height',
    () {
      final time = DateTime.utc(2026, 1, 1, 1).millisecondsSinceEpoch;
      for (final bad in [
        [time - 900000, 164, 46, 10800],
        [time, 0, 46, 10800],
        [time, 181, 46, 10800],
        [time, 164, 65, 10800],
        [time, 164, 46, -3],
        [time, 164, 46],
      ]) {
        final data = replayFixture();
        (data['rows'] as List)[4] = bad;
        expect(() => ReplaySnapshot.parse(data), throwsFormatException);
      }
    },
  );

  group('live flights', () {
    late HttpServer server;
    late void Function(HttpRequest) answer;

    setUp(() async {
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => server.close(force: true));
      server.listen((request) {
        request.response.headers.contentType = ContentType.json;
        answer(request);
        request.response.close();
      });
    });

    FlightsRequest request() => FlightsRequest(
      Destination.tryParse(
        ServiceMode.selfHosted,
        'http://127.0.0.1:${server.port}',
        allowLoopback: true,
      )!,
      token,
    );

    test('send only the session code', () async {
      late HttpRequest seen;
      answer = (request) {
        seen = request;
        request.response.write(
          flightReport(
            changes: {'timestamp': DateTime.now().millisecondsSinceEpoch},
          ),
        );
      };
      final report = await request().run();
      expect(report.aircraft.single.callsign, 'TEST12');
      expect('${seen.uri}', '/v1/flights');
      expect(seen.headers.value('authorization'), 'Bearer $token');
    });

    test('distinguish a disabled feed from a wait', () async {
      for (final (retry, seconds) in [(null, null), ('900', 900)]) {
        answer = (request) {
          request.response.statusCode = 503;
          if (retry != null) {
            request.response.headers.set('retry-after', retry);
          }
        };
        await expectLater(
          request().run(),
          throwsA(
            isA<ServiceRefused>()
                .having((e) => e.status, 'status', 503)
                .having((e) => e.retrySeconds, 'delay', seconds),
          ),
        );
      }
    });

    test('reject an oversized report', () async {
      answer = (request) => request.response.write(' ' * (256 * 1024 + 1));
      await expectLater(request().run(), throwsFormatException);
    });
  });
}
