import 'dart:convert';

final epoch = DateTime.utc(2026, 12, 29);

String fixture({
  DateTime? generated,
  List<num> coords = const [-147.205, 61.17, 5],
  num? mag = 1.3,
  String type = 'earthquake',
  int count = 1,
  int? time,
  String id = 'ak123',
}) {
  final timestamp = (generated ?? epoch).millisecondsSinceEpoch;
  return jsonEncode({
    'type': 'FeatureCollection',
    'metadata': {'generated': timestamp, 'count': count, 'status': 200},
    'features': List.filled(count, {
      'type': 'Feature',
      'id': id,
      'properties': {
        'type': type,
        'mag': mag,
        'time': time ?? timestamp - 2000,
        'updated': timestamp - 1000,
        'place': 'Test site',
      },
      'geometry': {'type': 'Point', 'coordinates': coords},
    }),
  });
}
