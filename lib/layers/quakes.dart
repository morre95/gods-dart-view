import "dart:convert";
import "dart:io";

import '../globe/view.dart';

class Quake {
  const Quake(this.point, this.place, this.depthKm, this.occurred);
  final Marker point;
  final String place;
  final double depthKm;
  final DateTime? occurred;

  String get magnitude => point.magnitude?.toStringAsFixed(1) ?? '—';
}

const samples = [
  Quake(
    (id: 'sample-1', lon: -117.0, lat: 24.0, magnitude: 4.0),
    'Baja California',
    12.5,
    null,
  ),
  Quake(
    (id: 'sample-2', lon: -149.0, lat: 61.0, magnitude: 5.2),
    'Southern Alaska',
    34,
    null,
  ),
  Quake(
    (id: 'sample-3', lon: -71.0, lat: -28.0, magnitude: 3.1),
    'Northern Chile',
    8,
    null,
  ),
];

const dailyFeed =
    'https://earthquake.usgs.gov/earthquakes/feed/v1.0/summary/all_day.geojson';
const maxBytes = 8 * 1024 * 1024;

Future<String> fetchDay() async {
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 6);
  Future<String> download() async {
    final request = await client.getUrl(Uri.parse(dailyFeed));
    request.followRedirects = false;
    final response = await request.close();
    if (response.statusCode != 200) {
      throw const HttpException('USGS unavailable');
    }
    final bytes = <int>[];
    await for (final chunk in response) {
      if (bytes.length + chunk.length > maxBytes) throw const FormatException();
      bytes.addAll(chunk);
    }
    return utf8.decode(bytes);
  }

  try {
    return await download().timeout(const Duration(seconds: 15));
  } finally {
    client.close(force: true);
  }
}

class Day {
  const Day(this.events, this.generated, this.fetched);
  final List<Quake> events;
  final DateTime generated;
  final DateTime fetched;
}

DateTime _timestamp(Object? value, DateTime latest) {
  if (value is! int || value <= 0 || value > latest.millisecondsSinceEpoch) {
    throw const FormatException('Invalid timestamp');
  }
  return DateTime.fromMillisecondsSinceEpoch(value, isUtc: true);
}

Day parseDay(String payload, DateTime fetched) {
  final json = jsonDecode(payload);
  if (json
      case {
        'type': 'FeatureCollection',
        'metadata': {
          'generated': final int stamp,
          'status': 200,
          'count': final int count,
        },
        'features': final List features,
      }
      when features.length == count) {
    final generated = _timestamp(
      stamp,
      fetched.add(const Duration(minutes: 5)),
    );
    final events = <Quake>[];
    final ids = <String>{};
    for (final feature in features) {
      if (feature
          case {
            'type': 'Feature',
            'id': final String id,
            'properties': {
              'type': final String type,
              'time': final int time,
              'updated': final int updated,
              'mag': final num? mag,
            },
            'geometry': {
              'type': 'Point',
              'coordinates': [final num lon, final num lat, final num depth],
            },
          }
          when lon.abs() <= 180 &&
              lat.abs() <= 90 &&
              depth.isFinite &&
              (mag == null || (mag.isFinite && mag <= 10)) &&
              id.trim().isNotEmpty &&
              id.length <= 128 &&
              ids.add(id)) {
        final revised = _timestamp(updated, generated);
        final observed = _timestamp(time, revised);
        if (type != 'earthquake') continue;
        final place = feature['properties']['place'];
        events.add(
          Quake(
            (
              id: id,
              lon: lon.toDouble(),
              lat: lat.toDouble(),
              magnitude: mag?.toDouble(),
            ),
            place is String && place.trim().isNotEmpty
                ? place
                : 'Unnamed location',
            depth.toDouble(),
            observed,
          ),
        );
      } else {
        throw const FormatException('Invalid USGS feature');
      }
    }
    events.sort((a, b) => b.occurred!.compareTo(a.occurred!));
    return Day(List.unmodifiable(events), generated, fetched.toUtc());
  }
  throw const FormatException('Invalid USGS collection');
}
