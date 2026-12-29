import 'package:flutter_test/flutter_test.dart';
import 'package:gods_dart_view/data/gateway.dart';
import 'package:gods_dart_view/data/live_flights.dart';
import 'package:gods_dart_view/globe/view.dart';
import 'package:gods_dart_view/layers/flights.dart';
import 'package:gods_dart_view/main.dart';
import 'package:material_ui/material_ui.dart';

import 'app_driver.dart';
import 'flight_fixture.dart';
import 'replay_fixture.dart';

void main() {
  late int calls;
  late Future<FlightReport> Function() reply;

  FlightReport current({List<Object?>? rows}) {
    final now = DateTime.now();
    final stamp = now.millisecondsSinceEpoch;
    return parseFlights(
      flightReport(
        rows:
            rows ??
            [
              aircraftRow({'observed': stamp - 2000}),
              aircraftRow({
                'id': 'adsb.lol:4600bb',
                'observed': stamp - 2000,
                'callsign': 'OTHER7',
                'category': 'A7',
              }),
            ],
        changes: {'timestamp': stamp},
      ),
      now,
    );
  }

  LiveFlights live(WidgetTester tester) =>
      tester.widget<GlobeView>(find.byType(GlobeView)).flights!;

  Future<void> connect(WidgetTester tester) async {
    calls = 0;
    reply = () async => current();
    await tester.pumpWidget(
      MainApp(
        sample: true,
        replayRequest: (_, _) =>
            FakeRequest(() async => ReplaySnapshot.parse(replayFixture())),
        flightsRequest: (_, _) => FakeRequest(() {
          calls++;
          return reply();
        }),
      ),
    );
    expect(find.text('Live aircraft'), findsNothing);
    await tap(tester, find.byTooltip('Settings'));
    await tap(tester, find.text('Self-hosted'));
    await enter(tester, 0, 'https://one.example');
    await enter(tester, 1, 'a' * 32);
    await tap(tester, find.text('Test connection'));
    await tap(tester, find.text('Enable service'));
  }

  Future<void> show(WidgetTester tester) =>
      tap(tester, find.bySemanticsLabel('Show live aircraft'));

  testWidgets('stays off after connecting until it is switched on', (
    tester,
  ) async {
    await connect(tester);
    expect(find.text('Live aircraft'), findsOneWidget);
    expect(calls, 0);
    await show(tester);
    expect(calls, 1);
    expect(find.textContaining('2 aircraft · Observed'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('finds an aircraft in the list, follows and releases it', (
    tester,
  ) async {
    await connect(tester);
    await show(tester);
    await tap(tester, find.byTooltip('Browse live aircraft'));
    await tester.enterText(find.byType(TextField), 'rotor');
    await tester.pump();
    expect(find.text('TEST12'), findsNothing);
    await tap(tester, find.text('OTHER7'));
    expect(find.text('Category  Rotorcraft'), findsOneWidget);
    await tap(tester, find.text('Follow'));
    expect(live(tester).following, 'adsb.lol:4600bb');
    await tap(tester, find.text('Following OTHER7 · Release'));
    expect(live(tester).following, isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('says when an open aircraft leaves the report', (tester) async {
    await connect(tester);
    await show(tester);
    await tap(tester, find.byTooltip('Browse live aircraft'));
    await tap(tester, find.text('TEST12'));
    reply = () async => current(rows: []);
    await tester.pump(const Duration(seconds: 16));
    await tester.pump();
    expect(find.text('This aircraft is no longer in the report.'), findsOne);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('disconnecting removes the layer and stops its requests', (
    tester,
  ) async {
    await connect(tester);
    await show(tester);
    await tap(tester, find.byTooltip('Settings'));
    await tap(tester, find.text('Disconnect'));
    expect(find.text('Live aircraft'), findsNothing);
    expect(live(tester).aircraft, isEmpty);
    await tester.pump(const Duration(minutes: 1));
    expect(calls, 1);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('pauses while the app is in the background', (tester) async {
    await connect(tester);
    await show(tester);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    await tester.pump(const Duration(minutes: 1));
    expect(calls, 1);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(calls, 2);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('an expired session is explained and leaves earthquakes on', (
    tester,
  ) async {
    await connect(tester);
    reply = () => throw const ServiceRefused(401);
    await show(tester);
    expect(find.textContaining('Session expired or invalid'), findsOneWidget);
    expect(find.textContaining('Sample · Simulated'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
