import 'package:flutter_test/flutter_test.dart';
import 'package:gods_dart_view/layers/flights.dart';

import 'flight_fixture.dart';

Aircraft only(Map<String, Object?> changes) => parseFlights(
  flightReport(rows: [aircraftRow(changes)]),
  observedAt,
).aircraft.single;

void main() {
  test('reads an observed aircraft with its units and time', () {
    final aircraft = only({});
    expect(aircraft.id, 'adsb.lol:4600aa');
    expect(aircraft.callsign, 'TEST12');
    expect((aircraft.lon, aircraft.lat), (24.5, 60.1));
    expect(aircraft.altitude, 11277.6);
    expect(aircraft.altitudeReference, AltitudeReference.ellipsoid);
    expect((aircraft.speed, aircraft.direction), (231.5, 270.5));
    expect(aircraft.category, 'Large');
    expect(
      aircraft.observed,
      observedAt.subtract(const Duration(milliseconds: 2500)),
    );
  });

  test('keeps the coverage and completeness of the report', () {
    final report = parseFlights(
      flightReport(changes: {'truncated': true, 'omitted': 4, 'delayed': true}),
      observedAt,
    );
    expect(report.area, (lat: 60.32, lon: 24.96, radiusKm: 463));
    expect((report.truncated, report.omitted, report.delayed), (true, 4, true));
    expect(report.generated, observedAt);
  });

  test('an unknown or unrecognized category stays unknown', () {
    expect(only({'category': null}).category, 'Unknown');
    expect(only({'category': 'D3'}).category, 'Unknown');
  });

  test('keeps missing measurements missing', () {
    final aircraft = only({
      'altitude': null,
      'altitudeReference': null,
      'speed': null,
      'direction': null,
      'callsign': null,
    });
    expect(aircraft.altitude, isNull);
    expect(aircraft.altitudeReference, isNull);
    expect(aircraft.speed, isNull);
    expect(aircraft.direction, isNull);
    expect(aircraft.callsign, isNull);
  });

  test('a position becomes stale a minute after its observation', () {
    final aircraft = only({'observed': observedAt.millisecondsSinceEpoch});
    expect(aircraft.stale(observedAt.add(const Duration(seconds: 59))), false);
    expect(aircraft.stale(observedAt.add(const Duration(seconds: 60))), true);
  });

  test('an area without aircraft is a valid empty report', () {
    expect(parseFlights(flightReport(rows: []), observedAt).aircraft, isEmpty);
  });

  test('rejects malformed, duplicate or future reports as a whole', () {
    for (final payload in [
      'null',
      '{}',
      flightReport(changes: {'version': 2}),
      flightReport(changes: {'type': 'replay'}),
      flightReport(
        changes: {
          'area': [60.32, 24.96],
        },
      ),
      flightReport(changes: {'omitted': -1}),
      flightReport(rows: [aircraftRow(), aircraftRow()]),
      flightReport(rows: List.filled(501, aircraftRow())),
      flightReport(
        rows: [
          aircraftRow({'id': ''}),
        ],
      ),
      flightReport(
        rows: [
          aircraftRow({'id': 'other:4600aa'}),
        ],
      ),
      flightReport(
        rows: [
          aircraftRow({'lat': 91}),
        ],
      ),
      flightReport(
        rows: [
          aircraftRow({'altitudeReference': null}),
        ],
      ),
      flightReport(
        rows: [
          aircraftRow({'altitudeReference': 'runway'}),
        ],
      ),
      flightReport(
        rows: [
          aircraftRow({'direction': 360}),
        ],
      ),
      flightReport(
        rows: [
          aircraftRow({'speed': -1}),
        ],
      ),
      flightReport(
        rows: [
          aircraftRow({'observed': observedAt.millisecondsSinceEpoch + 1}),
        ],
      ),
      flightReport(
        changes: {
          'timestamp': observedAt
              .add(const Duration(hours: 1))
              .millisecondsSinceEpoch,
        },
      ),
    ]) {
      expect(
        () => parseFlights(payload, observedAt),
        throwsFormatException,
        reason: payload,
      );
    }
  });
}
