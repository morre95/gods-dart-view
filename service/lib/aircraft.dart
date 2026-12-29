import 'dart:convert';
import 'dart:io';
import 'dart:math';

/// The operator chooses the area. Requests from a phone cannot change it.
typedef Area = ({double lat, double lon, int radiusNm});

const maxAircraft = 500;
const maxReplyBytes = 4 * 1024 * 1024;

const _metresPerFoot = 0.3048;
const _metresPerSecondPerKnot = 1852 / 3600;
const _privacyFlags = 4 | 8; // Privacy ICAO address, limited data display.

/// The provider asked for a pause before the next request.
class ProviderLimited implements Exception {
  const ProviderLimited(this.wait);
  final Duration wait;
}

/// No report exists yet and the provider may not be asked before the delay.
class FeedUnavailable implements Exception {
  const FeedUnavailable(this.retrySeconds);
  final int retrySeconds;
}

Future<String> fetchAdsbLol(Area area, {Uri? origin}) async {
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 6);
  Future<String> download() async {
    final request = await client.getUrl(
      (origin ?? Uri.https('api.adsb.lol')).resolve(
        '/v2/point/${area.lat}/${area.lon}/${area.radiusNm}',
      ),
    );
    request.followRedirects = false;
    final response = await request.close();
    if (response.statusCode == HttpStatus.tooManyRequests) {
      final header = response.headers[HttpHeaders.retryAfterHeader]?.join(',');
      final seconds = int.tryParse(header ?? '') ?? 900;
      throw ProviderLimited(Duration(seconds: seconds.clamp(1, 86400)));
    }
    if (response.statusCode != HttpStatus.ok) {
      throw const HttpException('adsb.lol unavailable');
    }
    final bytes = <int>[];
    await for (final chunk in response) {
      if (bytes.length + chunk.length > maxReplyBytes) {
        throw const FormatException('Oversized adsb.lol reply');
      }
      bytes.addAll(chunk);
    }
    return utf8.decode(bytes);
  }

  try {
    return await download().timeout(const Duration(seconds: 10));
  } finally {
    client.close(force: true);
  }
}

/// Converts a provider reply to metres, metres per second and UTC milliseconds.
Map<String, Object?> parseAdsbLol(
  String payload,
  Area area,
  DateTime received,
) {
  final latest = received.add(const Duration(minutes: 5));
  if (jsonDecode(payload) case {'now': final int now, 'ac': final List records}
      when now > 0 && now <= latest.millisecondsSinceEpoch) {
    var omitted = 0;
    final ids = <Object?>{};
    final found = <({num distance, Map<String, Object?> row})>[];
    for (final record in records) {
      if (record case {'category': final String category}
          when category.startsWith('C')) {
        continue; // Surface vehicles and fixed obstacles.
      }
      final row = _row(record, now);
      if (row == null || !ids.add(row['id'])) {
        omitted++;
        continue;
      }
      final distance = _finite((record as Map)['dst']) ?? double.infinity;
      found.add((distance: distance, row: row));
    }
    found.sort((a, b) => a.distance.compareTo(b.distance));
    return {
      'version': 1,
      'source': 'adsb.lol',
      'type': 'observed',
      'timestamp': now,
      'area': [area.lat, area.lon, area.radiusNm],
      'truncated': found.length > maxAircraft,
      'omitted': omitted,
      'rows': [for (final item in found.take(maxAircraft)) item.row],
    };
  }
  throw const FormatException('Invalid adsb.lol reply');
}

double? _finite(Object? value) =>
    value is num && value.isFinite ? value.toDouble() : null;

String? _matching(Object? value, RegExp pattern) =>
    value is String && pattern.hasMatch(value.trim()) ? value.trim() : null;

final _address = RegExp(r'^~?[0-9a-f]{6}$');
final _callsign = RegExp(r'^[A-Z0-9]{1,8}$');
final _category = RegExp(r'^[ABD][1-7]$'); // A zero means undeclared.

Map<String, Object?>? _row(Object? record, int now) {
  if (record
      case {
        'hex': final String hex,
        'lat': final num lat,
        'lon': final num lon,
        'seen_pos': final num age,
      }
      when _address.hasMatch(hex) &&
          lat.abs() <= 90 &&
          lon.abs() <= 180 &&
          age >= 0 &&
          age.isFinite) {
    final grounded = record['alt_baro'] == 'ground';
    final geometric = _finite(record['alt_geom']);
    final feet = grounded ? null : geometric ?? _finite(record['alt_baro']);
    final speed = _finite(record['gs']);
    final direction = _finite(record['track']);
    final flags = record['dbFlags'];
    final anonymous =
        hex.startsWith('~') || (flags is int && flags & _privacyFlags != 0);
    return {
      'id': 'adsb.lol:$hex',
      'observed': now - (age * 1000).round(),
      'lon': lon,
      'lat': lat,
      'altitude': feet == null ? null : feet * _metresPerFoot,
      'altitudeReference': feet == null
          ? null
          : geometric == null
          ? 'barometric'
          : 'ellipsoid',
      'grounded': grounded,
      'speed': speed == null || speed < 0
          ? null
          : speed * _metresPerSecondPerKnot,
      'direction': direction == null ? null : direction % 360,
      'callsign': anonymous ? null : _matching(record['flight'], _callsign),
      'category': _matching(record['category'], _category),
      'anonymous': anonymous,
    };
  }
  return null;
}

/// Shares the latest report between users. The provider is asked at most once
/// per [interval], and later after a refusal or an outage.
class AircraftFeed {
  AircraftFeed(
    this.area, {
    this.fetch = fetchAdsbLol,
    this.interval = const Duration(seconds: 15),
    this.now = DateTime.now,
  });

  final Area area;
  final Future<String> Function(Area) fetch;
  final Duration interval;
  final DateTime Function() now;

  Map<String, Object?>? _last;
  DateTime? _resume;
  int _failures = 0;
  Future<void>? _pending;

  /// A failed refresh returns the last report with `delayed` set.
  Future<Map<String, Object?>> read() async {
    if (_resume == null || !now().isBefore(_resume!)) {
      await (_pending ??= _refresh().whenComplete(() => _pending = null));
    }
    final last = _last;
    if (last == null) {
      final left = _resume!.difference(now()).inMicroseconds;
      throw FeedUnavailable(
        max(1, (left / Duration.microsecondsPerSecond).ceil()),
      );
    }
    return {...last, 'delayed': _failures > 0};
  }

  Future<void> _refresh() async {
    try {
      final next = parseAdsbLol(await fetch(area), area, now());
      final previous = _last?['timestamp'] as int?;
      if (previous != null && (next['timestamp'] as int) < previous) {
        throw const FormatException('Older adsb.lol reply');
      }
      _last = next;
      _failures = 0;
      _resume = now().add(interval);
    } on Exception catch (error) {
      _failures++;
      _resume = now().add(
        error is ProviderLimited
            ? error.wait
            : interval * (1 << min(_failures, 4)),
      );
    }
  }
}
