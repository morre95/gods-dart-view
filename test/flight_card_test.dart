import 'package:flutter_test/flutter_test.dart';
import 'package:gods_dart_view/layers/flights.dart';
import 'package:gods_dart_view/ui/flight_card.dart';
import 'package:material_ui/material_ui.dart';

import 'flight_fixture.dart';

void main() {
  bool? follow;

  Future<void> open(
    WidgetTester tester, {
    Map<String, Object?> aircraft = const {},
    Map<String, Object?> report = const {},
    Duration after = const Duration(seconds: 10),
    bool following = false,
  }) async {
    follow = null;
    final data = parseFlights(
      flightReport(rows: [aircraftRow(aircraft)], changes: report),
      observedAt,
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async => follow = await showModalBottomSheet<bool>(
              context: context,
              isScrollControlled: true,
              builder: (_) => FlightDetails(
                data.aircraft.single,
                data,
                now: observedAt.add(after),
                following: following,
              ),
            ),
            child: const Text('Open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
  }

  testWidgets('shows the source, age, coverage and measurements', (
    tester,
  ) async {
    await open(tester);
    expect(find.text('TEST12'), findsOneWidget);
    expect(find.text('Observed · 12 s ago'), findsOneWidget);
    expect(find.text('Category  Large'), findsOneWidget);
    expect(find.text('GPS altitude  11278 m'), findsOneWidget);
    expect(find.text('Speed  833 km/h   Direction  271°'), findsOneWidget);
    expect(
      find.textContaining('Within 463 km of 60.32°, 24.96°'),
      findsOneWidget,
    );
    expect(find.textContaining('adsb.lol'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('labels a stale position', (tester) async {
    await open(tester, after: const Duration(minutes: 3));
    expect(find.text('Stale · 3 min ago'), findsOneWidget);
  });

  testWidgets('says when a measurement is unknown', (tester) async {
    await open(
      tester,
      aircraft: {
        'altitude': null,
        'altitudeReference': null,
        'speed': null,
        'direction': null,
        'callsign': null,
        'category': null,
      },
    );
    expect(find.text('Unnamed aircraft'), findsOneWidget);
    expect(find.text('Category  Unknown'), findsOneWidget);
    expect(find.text('Altitude  Unknown'), findsOneWidget);
    expect(find.text('Speed  Unknown   Direction  Unknown'), findsOneWidget);
  });

  testWidgets('does not show the address of an anonymous aircraft', (
    tester,
  ) async {
    await open(tester, aircraft: {'anonymous': true, 'callsign': null});
    expect(find.text('Anonymous aircraft'), findsOneWidget);
    expect(find.textContaining('4600aa'), findsNothing);
  });

  testWidgets('discloses an incomplete or delayed report', (tester) async {
    await open(
      tester,
      report: {'truncated': true, 'omitted': 4, 'delayed': true},
    );
    expect(find.textContaining('Only the nearest'), findsOneWidget);
    expect(
      find.textContaining('4 aircraft sent no usable position'),
      findsOneWidget,
    );
    expect(find.textContaining('last refresh failed'), findsOneWidget);
  });

  testWidgets('follows the aircraft', (tester) async {
    await open(tester);
    await tester.tap(find.text('Follow'));
    await tester.pumpAndSettle();
    expect(follow, isTrue);
  });

  testWidgets('releases a followed aircraft', (tester) async {
    await open(tester, following: true);
    await tester.tap(find.text('Stop following'));
    await tester.pumpAndSettle();
    expect(follow, isFalse);
  });

  testWidgets('says when the aircraft is on the ground', (tester) async {
    await open(
      tester,
      aircraft: {'grounded': true, 'altitude': null, 'altitudeReference': null},
    );
    expect(find.text('Altitude  On the ground'), findsOneWidget);
  });

  testWidgets('labels a barometric altitude', (tester) async {
    await open(tester, aircraft: {'altitudeReference': 'barometric'});
    expect(find.text('Pressure altitude  11278 m'), findsOneWidget);
  });
}
