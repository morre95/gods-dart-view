import 'dart:convert';
import 'dart:io';

import 'access.dart';

// GDV 02 is fictional. Each row is [UTC milliseconds, lon, lat, ellipsoid m].
final _flight = [
  for (var i = 0; i < 9; i++)
    [
      DateTime.utc(2026, 1, 1, 0, i * 15).millisecondsSinceEpoch,
      (344 + 4 * i) % 360 - 180,
      const [46, 47, 48, 49, 50, 50.5, 50.2, 49.7, 49][i],
      10800,
    ],
];

Map<String, Object> _snapshot(Uri uri) {
  final params = uri.queryParametersAll;
  const keys = {'provider', 'west', 'south', 'east', 'north', 'limit'};
  if (uri.hasScheme ||
      uri.hasAuthority ||
      uri.hasFragment ||
      params.keys.any((key) => !keys.contains(key)) ||
      params.values.any((values) => values.length != 1) ||
      params['provider']?.single != 'fixture') {
    throw const FormatException();
  }
  double coordinate(String key, int max) {
    final value = double.parse(params[key]?.single ?? '');
    if (!value.isFinite || value.abs() > max) throw const FormatException();
    return value;
  }

  final west = coordinate('west', 180);
  final east = coordinate('east', 180);
  final south = coordinate('south', 90);
  final north = coordinate('north', 90);
  final width = east < west ? 360 - west + east : east - west;
  final limit = int.parse(params['limit']?.single ?? '9', radix: 10);
  if (width <= 0 ||
      width > 60 ||
      north <= south ||
      north - south > 30 ||
      limit < 1 ||
      limit > 9) {
    throw const FormatException();
  }

  final matches = _flight.where((row) {
    final lon = row[1], lat = row[2];
    // Distance east from the western edge also identifies +180 with -180.
    return (lon - west) % 360 <= width && south <= lat && lat <= north;
  }).toList();

  return {
    'version': 1,
    'source': 'fixture',
    'id': 'fixture:GDV02',
    'type': 'replay',
    'timestamp': _flight.last.first,
    'revision': 1,
    'extent': [west, south, east, north],
    'truncated': matches.length > limit,
    'rows': matches.take(limit).toList(),
  };
}

Future<HttpServer> serve({
  required Map<String, Session> sessions,
  int port = 8787,
  DateTime Function() now = DateTime.now,
}) async {
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, port);
  server.idleTimeout = const Duration(seconds: 5);
  server.serverHeader = null;
  server.listen((request) async {
    final response = request.response;
    response.headers.contentType = ContentType.json;
    response.headers.set(HttpHeaders.cacheControlHeader, 'no-store');
    response.headers.set('X-Content-Type-Options', 'nosniff');
    void error(int status, String message) {
      response.statusCode = status;
      response.write(jsonEncode({'error': message}));
    }

    try {
      final headers = request.headers;
      final session = authenticate(headers, sessions, now());
      if (headerSize(headers) > 4096) {
        error(431, 'headers too large');
      } else if (headers[HttpHeaders.hostHeader]?.join(',') !=
          '127.0.0.1:${server.port}') {
        error(400, 'invalid request');
      } else if (request.method != 'GET') {
        response.headers.set(HttpHeaders.allowHeader, 'GET');
        error(405, 'method not allowed');
      } else if (request.uri.path != '/v1/aircraft') {
        error(404, 'not found');
      } else if (request.contentLength > 0 ||
          request.headers.chunkedTransferEncoding ||
          request.uri.query.length > 256) {
        error(400, 'invalid request');
      } else if (session == null) {
        response.headers.set(HttpHeaders.wwwAuthenticateHeader, 'Bearer');
        error(401, 'session required');
      } else if (!session.canReplay) {
        error(403, 'access denied');
      } else {
        response.write(jsonEncode(_snapshot(request.uri)));
      }
    } on FormatException {
      error(400, 'invalid request');
    }
    await response.close();
  });
  return server;
}
