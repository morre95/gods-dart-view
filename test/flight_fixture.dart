import 'dart:convert';

final observedAt = DateTime.utc(2026, 12, 29, 12);

/// An invented aircraft in the service's live report format.
Map<String, Object?> aircraftRow([Map<String, Object?> changes = const {}]) => {
  'id': 'adsb.lol:4600aa',
  'observed': observedAt.millisecondsSinceEpoch - 2500,
  'lon': 24.5,
  'lat': 60.1,
  'altitude': 11277.6,
  'altitudeReference': 'ellipsoid',
  'grounded': false,
  'speed': 231.5,
  'direction': 270.5,
  'callsign': 'TEST12',
  'category': 'A3',
  'anonymous': false,
  ...changes,
};

String flightReport({
  List<Object?>? rows,
  Map<String, Object?> changes = const {},
}) => jsonEncode({
  'version': 1,
  'source': 'adsb.lol',
  'type': 'observed',
  'timestamp': observedAt.millisecondsSinceEpoch,
  'area': [60.32, 24.96, 250],
  'truncated': false,
  'omitted': 0,
  'delayed': false,
  'rows': rows ?? [aircraftRow()],
  ...changes,
});
