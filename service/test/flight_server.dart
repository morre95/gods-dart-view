// Device checks only. Serves invented aircraft, then exhausts a pretend quota.
// Never use this synthetic session with the regular service.
import 'dart:convert';
import 'dart:io';

import 'package:gdv_service/access.dart';
import 'package:gdv_service/aircraft.dart';
import 'package:gdv_service/snapshots.dart';

const _reads = 8;

Future<void> main() async {
  var used = 0;
  Future<String> invent(Area area) async {
    if (used == _reads) throw const ProviderLimited(Duration(minutes: 15));
    final step = used++;
    return jsonEncode({
      'now': DateTime.now().millisecondsSinceEpoch,
      'ac': [
        for (final (i, (name, lat, lon, track, east, north)) in const [
          ('EAST1', 60.3, 23.0, 90, 0.12, 0.0),
          ('NORTH2', 59.4, 24.9, 0, 0.0, 0.06),
          ('WEST3', 61.2, 27.0, 270, -0.12, 0.0),
        ].indexed)
          {
            'hex': '00000${i + 1}',
            'flight': name,
            'category': 'A3',
            'alt_geom': 36000,
            'gs': 450,
            'track': track,
            'lat': lat + north * step,
            'lon': lon + east * step,
            'seen_pos': 1,
          },
        {'hex': '~000004', 'lat': 60.9, 'lon': 24.0, 'seen_pos': 90},
        {'hex': '000005'},
      ],
    });
  }

  await serve(
    sessions: {
      'a' * 32: Session(
        user: 'test',
        expires: DateTime.now().add(const Duration(minutes: 30)),
        canViewFlights: true,
        publicScope: 'fixture',
      ),
    },
    flights: AircraftFeed((
      lat: 60.32,
      lon: 24.96,
      radiusNm: 250,
    ), fetch: invent),
  );
  stdout.writeln('Invented aircraft on loopback. Restart before each run.');
}
