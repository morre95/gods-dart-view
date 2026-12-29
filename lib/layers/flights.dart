import 'dart:convert';

/// Satellite navigation measures height above the ellipsoid. Barometric
/// altitude assumes standard pressure and can differ by hundreds of metres.
enum AltitudeReference { ellipsoid, barometric }

/// Emitter categories broadcast by the aircraft. Others stay unknown.
const _categories = {
  'A1': 'Light',
  'A2': 'Small',
  'A3': 'Large',
  'A4': 'High vortex large',
  'A5': 'Heavy',
  'A6': 'High performance',
  'A7': 'Rotorcraft',
  'B1': 'Glider',
  'B2': 'Lighter than air',
  'B3': 'Parachutist',
  'B4': 'Ultralight',
  'B6': 'Uncrewed',
  'B7': 'Space vehicle',
};

String ago(DateTime time, DateTime now) {
  final age = now.difference(time);
  return age.inMinutes > 0
      ? '${age.inMinutes} min ago'
      : '${age.isNegative ? 0 : age.inSeconds} s ago';
}

class Aircraft {
  const Aircraft._({
    required this.id,
    required this.observed,
    required this.lon,
    required this.lat,
    required this.altitude,
    required this.altitudeReference,
    required this.grounded,
    required this.speed,
    required this.direction,
    required this.callsign,
    required this.category,
    required this.anonymous,
  });

  final String id;
  final DateTime observed;
  final double lon;
  final double lat;

  /// Metres relative to [altitudeReference].
  final double? altitude;
  final AltitudeReference? altitudeReference;
  final bool grounded;

  /// Ground speed in metres per second.
  final double? speed;

  /// Degrees clockwise from true north.
  final double? direction;
  final String? callsign;
  final String category;
  final bool anonymous;

  bool stale(DateTime now) =>
      now.difference(observed) >= const Duration(minutes: 1);
}

class FlightReport {
  const FlightReport._(
    this.aircraft,
    this.generated,
    this.area, {
    required this.truncated,
    required this.omitted,
    required this.delayed,
  });

  final List<Aircraft> aircraft;
  final DateTime generated;
  final ({double lat, double lon, int radiusKm}) area;

  /// The service left out aircraft beyond its limit.
  final bool truncated;

  /// Aircraft heard without a usable position.
  final int omitted;

  /// The latest refresh failed, so this is an earlier report.
  final bool delayed;
}

FlightReport parseFlights(String payload, DateTime received) {
  final latest = received.add(const Duration(minutes: 5));
  if (jsonDecode(payload)
      case {
        'version': 1,
        'source': 'adsb.lol',
        'type': 'observed',
        'timestamp': final int stamp,
        'area': [final num lat, final num lon, final int radius],
        'truncated': final bool truncated,
        'omitted': final int omitted,
        'delayed': final bool delayed,
        'rows': final List rows,
      }
      when stamp > 0 &&
          stamp <= latest.millisecondsSinceEpoch &&
          lat.abs() <= 90 &&
          lon.abs() <= 180 &&
          radius > 0 &&
          omitted >= 0 &&
          rows.length <= 500) {
    final aircraft = [for (final row in rows) _aircraft(row, stamp)];
    if (aircraft.map((e) => e.id).toSet().length != aircraft.length) {
      throw const FormatException('Duplicate aircraft');
    }
    return FlightReport._(
      List.unmodifiable(aircraft),
      DateTime.fromMillisecondsSinceEpoch(stamp, isUtc: true),
      (
        lat: lat.toDouble(),
        lon: lon.toDouble(),
        radiusKm: (radius * 1.852).round(),
      ),
      truncated: truncated,
      omitted: omitted,
      delayed: delayed,
    );
  }
  throw const FormatException('Invalid flight report');
}

final _id = RegExp(r'^adsb\.lol:~?[0-9a-f]{6}$');

Aircraft _aircraft(Object? row, int generated) {
  if (row
      case {
        'id': final String id,
        'observed': final int observed,
        'lon': final num lon,
        'lat': final num lat,
        'altitude': final num? altitude,
        'altitudeReference': final String? reference,
        'grounded': final bool grounded,
        'speed': final num? speed,
        'direction': final num? direction,
        'callsign': final String? callsign,
        'category': final String? category,
        'anonymous': final bool anonymous,
      }
      when _id.hasMatch(id) &&
          observed > 0 &&
          observed <= generated &&
          lon.abs() <= 180 &&
          lat.abs() <= 90 &&
          (altitude == null) == (reference == null) &&
          (altitude == null || altitude.isFinite) &&
          (speed == null || (speed >= 0 && speed.isFinite)) &&
          (direction == null || (direction >= 0 && direction < 360)) &&
          (callsign == null || callsign.length <= 8)) {
    return Aircraft._(
      id: id,
      observed: DateTime.fromMillisecondsSinceEpoch(observed, isUtc: true),
      lon: lon.toDouble(),
      lat: lat.toDouble(),
      altitude: altitude?.toDouble(),
      altitudeReference: switch (reference) {
        null => null,
        'ellipsoid' => AltitudeReference.ellipsoid,
        'barometric' => AltitudeReference.barometric,
        _ => throw const FormatException('Unknown altitude reference'),
      },
      grounded: grounded,
      speed: speed?.toDouble(),
      direction: direction?.toDouble(),
      callsign: callsign,
      category: _categories[category] ?? 'Unknown',
      anonymous: anonymous,
    );
  }
  throw const FormatException('Invalid aircraft');
}
