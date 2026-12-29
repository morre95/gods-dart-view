import 'dart:convert';
import 'dart:io';

/// Only a full GDV 02 run fits the 40-second playback controls.
class ReplaySnapshot {
  ReplaySnapshot._(this.revision, this.timestamp, this.rows)
    : fetched = DateTime.now().toUtc();

  final int revision;
  final DateTime timestamp;
  final DateTime fetched;
  final List<List<num>> rows;

  static ReplaySnapshot parse(Object? data) {
    if (data
        case {
          'version': 1,
          'source': 'fixture',
          'type': 'replay',
          'id': 'fixture:GDV02',
          'timestamp': final int stamp,
          'revision': final int revision,
          'extent': [160, 40, -160, 60],
          'truncated': false,
          'rows': final List raw,
        }
        when raw.length == 9 && revision > 0) {
      final end = DateTime.utc(2026, 1, 1, 2);
      if (stamp != end.millisecondsSinceEpoch) throw const FormatException();
      final rows = <List<num>>[];
      for (final (i, row) in raw.indexed) {
        if (row case [final int time, final num lon, final num lat, 10800]
            when time == stamp - (8 - i) * 900000 &&
                lon.abs() >= 160 &&
                lon.abs() <= 180 &&
                lat >= 40 &&
                lat <= 60) {
          rows.add(List<num>.unmodifiable([time, lon, lat, 10800]));
        } else {
          throw const FormatException('Invalid flight position');
        }
      }
      return ReplaySnapshot._(revision, end, List.unmodifiable(rows));
    }
    throw const FormatException('Expected a complete GDV 02 replay');
  }
}

Future<ReplaySnapshot> fetchLocalReplay({int port = 8787}) async {
  final client = HttpClient()..findProxy = null;
  Future<ReplaySnapshot> download() async {
    final request = await client.getUrl(
      Uri.parse(
        'http://127.0.0.1:$port/v1/aircraft?provider=fixture'
        '&west=160&south=40&east=-160&north=60&limit=9',
      ),
    );
    request.followRedirects = false;
    final response = await request.close();
    if (response.statusCode != 200 ||
        response.headers.contentType?.mimeType != 'application/json') {
      throw const HttpException('Local replay unavailable');
    }
    final bytes = <int>[];
    await for (final chunk in response) {
      if (bytes.length + chunk.length > 4096) throw const FormatException();
      bytes.addAll(chunk);
    }
    return ReplaySnapshot.parse(jsonDecode(utf8.decode(bytes)));
  }

  try {
    return await download().timeout(const Duration(seconds: 4));
  } finally {
    client.close(force: true);
  }
}
