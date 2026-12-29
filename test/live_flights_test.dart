import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:gods_dart_view/data/gateway.dart';
import 'package:gods_dart_view/data/live_flights.dart';
import 'package:gods_dart_view/layers/flights.dart';

import 'flight_fixture.dart';

FlightReport report({
  List<Object?>? rows,
  Map<String, Object?> changes = const {},
}) => parseFlights(flightReport(rows: rows, changes: changes), observedAt);

void main() {
  late DateTime clock;
  late int calls;
  late Future<FlightReport?> Function() reply;
  late LiveFlights live;
  late List<Map<String, Object>> sent;

  setUp(() {
    clock = observedAt;
    calls = 0;
    reply = () async => report();
    sent = [];
    live = LiveFlights(
      now: () => clock,
      load: () {
        calls++;
        return reply();
      },
    )..connect(sent.add);
    addTearDown(live.dispose);
  });

  Future<void> settle() => Future<void>.delayed(Duration.zero);
  Future<void> show() async {
    live.setConnected(true);
    live.setVisible(true);
    await settle();
  }

  test('asks for nothing until connected and switched on', () async {
    live.setVisible(true);
    expect(live.visible, isFalse);
    live.setConnected(true);
    await settle();
    expect(calls, 0);
    live.setVisible(true);
    await settle();
    expect(calls, 1);
    expect(live.aircraft.single.callsign, 'TEST12');
    expect(live.status, 'adsb.lol · 0 s ago\n1 aircraft · Observed');
  });

  testWidgets('polls while visible and stops in the background', (
    tester,
  ) async {
    live.setConnected(true);
    live.setVisible(true);
    await tester.pump();
    await tester.pump(const Duration(seconds: 15));
    expect(calls, 2);
    live.setForeground(false);
    await tester.pump(const Duration(minutes: 2));
    expect(calls, 2);
    live.setForeground(true);
    await tester.pump();
    expect(calls, 3);
    live.setVisible(false);
    await tester.pump(const Duration(minutes: 2));
    expect(calls, 3);
    expect(live.aircraft, isEmpty);
    expect(sent.last['rows'], isEmpty);
  });

  test('a late reply cannot return after disconnecting', () async {
    final pending = Completer<FlightReport?>();
    reply = () => pending.future;
    await show();
    live.setConnected(false);
    pending.complete(report());
    await settle();
    expect(live.report, isNull);
    expect(live.visible, isFalse);
  });

  test(
    'an outage keeps the last report visibly stale, then expires it',
    () async {
      await show();
      reply = () => throw const ServiceRefused(429, retrySeconds: 30);
      clock = observedAt.add(const Duration(minutes: 2));
      await live.refresh();
      expect(live.aircraft, hasLength(1));
      expect(live.stale, isTrue);
      expect(live.status, contains('Stale · 2 min ago'));
      expect((sent.last['rows'] as List).single, contains(true));
      clock = observedAt.add(const Duration(minutes: 10));
      await live.refresh();
      expect(live.aircraft, isEmpty);
      expect(live.status, contains('Expired'));
      expect(sent.last['rows'], isEmpty);
    },
  );

  test('a delayed or older report is marked stale', () async {
    reply = () async => report(changes: {'delayed': true});
    await show();
    expect(live.stale, isTrue);
    reply = () async => report(
      rows: [],
      changes: {'timestamp': observedAt.millisecondsSinceEpoch - 60000},
    );
    await live.refresh();
    expect(live.aircraft, hasLength(1));
  });

  testWidgets('a refused session clears the aircraft and stops asking', (
    tester,
  ) async {
    for (final (refusal, message) in [
      (const ServiceRefused(401), 'Session expired or invalid'),
      (const ServiceRefused(403), 'cannot view live aircraft'),
      (const ServiceRefused(503), 'Live aircraft are off'),
    ]) {
      reply = () async => report();
      live.setVisible(false);
      live.setConnected(true);
      live.setVisible(true);
      await tester.pump();
      expect(live.aircraft, hasLength(1));
      reply = () => throw refusal;
      await live.refresh();
      final before = calls;
      await tester.pump(const Duration(minutes: 5));
      expect(calls, before);
      expect(live.aircraft, isEmpty);
      expect(live.status, contains(message));
    }
  });

  testWidgets('waits as asked, but checks at least once a minute', (
    tester,
  ) async {
    live.setConnected(true);
    reply = () => throw const ServiceRefused(503, retrySeconds: 900);
    live.setVisible(true);
    await tester.pump();
    expect(live.status, contains('Waiting for adsb.lol'));
    await tester.pump(const Duration(seconds: 59));
    expect(calls, 1);
    await tester.pump(const Duration(seconds: 1));
    expect(calls, 2);
    live.setVisible(false);
  });

  group('globe', () {
    test('receives bounded batches with height, direction and age', () async {
      reply = () async => report(
        rows: [
          for (var i = 0; i < 130; i++)
            aircraftRow({
              'id': 'adsb.lol:${i.toRadixString(16).padLeft(6, '0')}',
              if (i == 0) ...{
                'altitude': null,
                'altitudeReference': null,
                'direction': null,
              },
            }),
        ],
      );
      sent.clear();
      await show();
      final batches = sent.where((m) => (m['rows'] as List).isNotEmpty);
      expect(batches.map((m) => (m['rows'] as List).length), [128, 2]);
      expect(batches.map((m) => (m['first'], m['last'])), [
        (true, false),
        (false, true),
      ]);
      expect((batches.first['rows'] as List).first, [
        'adsb.lol:000000',
        24.5,
        60.1,
        0,
        null,
        false,
        false,
      ]);
      expect((batches.first['rows'] as List)[1][3], 11277.6);
    });

    test('accepts a tap only from the current report', () async {
      await show();
      final current = sent.last['revision'];
      const id = 'adsb.lol:4600aa';
      expect(live.pick({'id': id, 'revision': current}), id);
      expect(live.pick({'id': 'other', 'revision': current}), isNull);
      expect(live.pick({'id': id, 'revision': 0}), isNull);
    });

    test('follows until released or missing from a report', () async {
      const id = 'adsb.lol:4600aa';
      await show();
      live.follow(id);
      expect(sent.last['following'], id);
      live.released({'revision': 0});
      expect(live.following, id);
      live.released({'revision': sent.last['revision']});
      expect(live.following, isNull);
      live.follow(id);
      reply = () async => report(rows: []);
      await live.refresh();
      expect(live.following, isNull);
    });

    test('gets the current report again when it is recreated', () async {
      await show();
      live.connect(null);
      sent.clear();
      live.connect(sent.add);
      expect((sent.single['rows'] as List), hasLength(1));
    });
  });
}
