import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:gdv_service/aircraft.dart';
import 'package:test/test.dart';

const area = (lat: 60.32, lon: 24.96, radiusNm: 250);
final start = DateTime.utc(2026, 12, 29, 12);

/// Invented aircraft in the documented adsb.lol v2 shape.
Map<String, Object?> record([Map<String, Object?> changes = const {}]) => {
  'hex': '4600aa',
  'type': 'adsb_icao',
  'flight': 'TEST12  ',
  'alt_baro': 36000,
  'alt_geom': 37000,
  'gs': 450,
  'track': 270.5,
  'category': 'A3',
  'lat': 60.1,
  'lon': 24.5,
  'seen_pos': 2.5,
  'dst': 20.0,
  ...changes,
};

String reply(List<Object?> records, {DateTime? now}) => jsonEncode({
  'msg': 'No error',
  'now': (now ?? start).millisecondsSinceEpoch,
  'total': records.length,
  'ac': records,
});

Map<String, Object?> parse(List<Object?> records) =>
    parseAdsbLol(reply(records), area, start);

Map<String, Object?> only(Map<String, Object?> changes) =>
    (parse([record(changes)])['rows'] as List).single;

void main() {
  group('adsb.lol records', () {
    test('convert units and derive the observation time', () {
      expect(only({}), {
        'id': 'adsb.lol:4600aa',
        'observed': start.millisecondsSinceEpoch - 2500,
        'lon': 24.5,
        'lat': 60.1,
        'altitude': closeTo(11277.6, 0.01),
        'altitudeReference': 'ellipsoid',
        'grounded': false,
        'speed': closeTo(231.5, 0.01),
        'direction': 270.5,
        'callsign': 'TEST12',
        'category': 'A3',
        'anonymous': false,
      });
    });

    test('declare barometric altitude when no geometric altitude exists', () {
      final row = only({'alt_geom': null});
      expect(row['altitude'], closeTo(10972.8, 0.01));
      expect(row['altitudeReference'], 'barometric');
    });

    test('keep missing values missing', () {
      final row = only({
        'alt_baro': null,
        'alt_geom': null,
        'gs': null,
        'track': null,
        'flight': '        ',
        'category': null,
      });
      for (final key in [
        'altitude',
        'altitudeReference',
        'speed',
        'direction',
        'callsign',
        'category',
      ]) {
        expect(row, containsPair(key, null));
      }
    });

    test('report no altitude for an aircraft on the ground', () {
      final row = only({'alt_baro': 'ground'});
      expect(row['grounded'], isTrue);
      expect(row['altitude'], isNull);
    });

    test('treat an undeclared emitter category as unknown', () {
      expect(only({'category': 'A0'})['category'], isNull);
      expect(only({'category': 'heavy'})['category'], isNull);
    });

    test('withhold the callsign of anonymous and privacy-listed aircraft', () {
      for (final changes in [
        {'hex': '~2a01bc'},
        {'dbFlags': 4},
        {'dbFlags': 8},
      ]) {
        final row = only(changes);
        expect(row['anonymous'], isTrue, reason: '$changes');
        expect(row['callsign'], isNull, reason: '$changes');
      }
      expect(only({'dbFlags': 2})['anonymous'], isFalse);
    });

    test('count records without a usable position', () {
      final data = parse([
        record(),
        record({'hex': '4600ab', 'lat': null, 'lon': null}),
        record({'hex': '4600ac', 'lat': 91}),
        record({'hex': '4600ad', 'seen_pos': null}),
        record({'hex': 'nonsense'}),
        record(),
        'text',
      ]);
      expect(data['rows'], hasLength(1));
      expect(data['omitted'], 6);
    });

    test('leave out surface vehicles and obstacles', () {
      final data = parse([
        record({'category': 'C2'}),
      ]);
      expect(data['rows'], isEmpty);
      expect(data['omitted'], 0);
    });

    test('keep the aircraft nearest the centre and disclose truncation', () {
      final data = parse([
        for (var i = maxAircraft; i >= 0; i--)
          record({'hex': i.toRadixString(16).padLeft(6, '0'), 'dst': i}),
      ]);
      final rows = data['rows'] as List;
      expect(rows, hasLength(maxAircraft));
      expect(rows.first['id'], 'adsb.lol:000000');
      expect(data['truncated'], isTrue);
    });

    test('state the source, time and area', () {
      expect(parse([]), {
        'version': 1,
        'source': 'adsb.lol',
        'type': 'observed',
        'timestamp': start.millisecondsSinceEpoch,
        'area': [60.32, 24.96, 250],
        'truncated': false,
        'omitted': 0,
        'rows': isEmpty,
      });
    });

    test('reject a reply that is not a complete result', () {
      for (final payload in [
        'null',
        '{}',
        '<html>',
        jsonEncode({'now': 0, 'ac': []}),
        jsonEncode({'now': start.millisecondsSinceEpoch}),
        reply([], now: start.add(const Duration(hours: 1))),
      ]) {
        expect(
          () => parseAdsbLol(payload, area, start),
          throwsFormatException,
          reason: payload,
        );
      }
    });
  });

  group('refresh', () {
    late DateTime clock;
    late int calls;
    late Future<String> Function() next;
    late AircraftFeed feed;

    setUp(() {
      clock = start;
      calls = 0;
      next = () async => reply([record()], now: clock);
      feed = AircraftFeed(
        area,
        now: () => clock,
        fetch: (_) {
          calls++;
          return next();
        },
      );
    });

    void advance(int seconds) => clock = clock.add(Duration(seconds: seconds));

    test(
      'shares one provider read between callers and within the interval',
      () async {
        final gate = Completer<String>();
        next = () => gate.future;
        final both = Future.wait([feed.read(), feed.read()]);
        gate.complete(reply([record()]));
        await both;
        advance(14);
        await feed.read();
        expect(calls, 1);
        advance(1);
        next = () async => reply([record()], now: clock);
        await feed.read();
        expect(calls, 2);
      },
    );

    test('waits for Retry-After and keeps the last report', () async {
      final first = await feed.read();
      expect(first['delayed'], isFalse);
      advance(15);
      next = () => throw const ProviderLimited(Duration(seconds: 600));
      final kept = await feed.read();
      expect(kept['timestamp'], first['timestamp']);
      expect(kept['delayed'], isTrue);
      advance(599);
      await feed.read();
      expect(calls, 2);
      advance(1);
      next = () async => reply([record()], now: clock);
      expect((await feed.read())['delayed'], isFalse);
      expect(calls, 3);
    });

    test('backs off after repeated failures', () async {
      next = () => throw const SocketException('offline');
      for (final wait in [30, 60, 120, 240, 240]) {
        await expectLater(
          feed.read(),
          throwsA(
            isA<FeedUnavailable>().having((e) => e.retrySeconds, 'wait', wait),
          ),
        );
        advance(wait);
      }
      expect(calls, 5);
    });

    test('does not replace a report with an older one', () async {
      final first = await feed.read();
      advance(15);
      next = () async =>
          reply([], now: start.subtract(const Duration(hours: 1)));
      final kept = await feed.read();
      expect(kept['rows'], first['rows']);
      expect(kept['delayed'], isTrue);
    });
  });

  group('adsb.lol request', () {
    late HttpServer provider;
    late void Function(HttpRequest) answer;

    setUp(() async {
      provider = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      provider.listen((request) {
        answer(request);
        request.response.close();
      });
    });
    tearDown(() => provider.close(force: true));

    Future<String> fetch() =>
        fetchAdsbLol(area, origin: Uri.http('127.0.0.1:${provider.port}'));

    test('asks for the configured area only', () async {
      late Uri asked;
      answer = (request) {
        asked = request.uri;
        request.response.write('{}');
      };
      expect(await fetch(), '{}');
      expect('$asked', '/v2/point/60.32/24.96/250');
    });

    test(
      'reads Retry-After, with a fallback for a missing or odd value',
      () async {
        for (final (header, seconds) in [
          ('120', 120),
          ('999999999', 86400),
          ('0', 1),
          ('soon', 900),
          (null, 900),
        ]) {
          answer = (request) {
            request.response.statusCode = 429;
            if (header != null) {
              request.response.headers.set(
                HttpHeaders.retryAfterHeader,
                header,
              );
            }
          };
          await expectLater(
            fetch(),
            throwsA(
              isA<ProviderLimited>().having(
                (e) => e.wait.inSeconds,
                'wait',
                seconds,
              ),
            ),
            reason: header,
          );
        }
      },
    );

    test('refuses redirects and oversized replies', () async {
      answer = (request) => request.response
        ..statusCode = 302
        ..headers.set(HttpHeaders.locationHeader, 'https://other.example/');
      await expectLater(fetch(), throwsA(isA<HttpException>()));
      answer = (request) => request.response.write('x' * (maxReplyBytes + 1));
      await expectLater(fetch(), throwsFormatException);
    });
  });
}
