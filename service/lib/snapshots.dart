import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'access.dart';
import 'aircraft.dart';
import 'budget.dart';
import 'provider.dart';

({String source, Query query}) _parse(Uri uri) {
  final params = uri.queryParametersAll;
  const keys = {'provider', 'west', 'south', 'east', 'north', 'limit'};
  if (uri.hasScheme ||
      uri.hasAuthority ||
      uri.hasFragment ||
      params.keys.any((key) => !keys.contains(key)) ||
      params.values.any((values) => values.length != 1)) {
    throw const FormatException();
  }
  final source = params['provider']?.single;
  if (source != 'fixture' && source != 'keyed-fixture') {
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

  return (
    source: source!,
    query: (west: west, south: south, east: east, north: north, limit: limit),
  );
}

Map<String, Object> _snapshot(String source, Query query, List<Fix> flight) {
  final (:west, :south, :east, :north, :limit) = query;
  final width = (east - west) % 360;
  final matches = flight
      .where(
        (fix) =>
            (fix.lon - west) % 360 <= width &&
            south <= fix.lat &&
            fix.lat <= north,
      )
      .take(limit + 1)
      .toList();
  return {
    'version': 1,
    'source': source,
    'id': '$source:GDV02',
    'type': 'replay',
    'timestamp': DateTime.utc(2026, 1, 1, 2).millisecondsSinceEpoch,
    'revision': 1,
    'extent': [west, south, east, north],
    'truncated': matches.length > limit,
    'rows': [
      for (final fix in matches.take(limit))
        [fix.time, fix.lon, fix.lat, fix.height],
    ],
  };
}

class _Refused implements Exception {
  const _Refused(this.status, this.message);
  final int status;
  final String message;
}

Future<HttpServer> serve({
  required Map<String, Session> sessions,
  int port = 8787,
  DateTime Function() now = DateTime.now,
  Budget? budget,
  ReplayProvider? provider,
  ReplayProvider? keyedFixture,
  AircraftFeed? flights,
}) async {
  final users = budget ?? Budget();
  final fixture = provider ?? ReplayProvider(budget: users);
  final invalid = Budget(perUser: 10);

  Future<Map<String, Object?>> readReplay(Uri uri, Session session) async {
    if (!session.canReplay) throw const _Refused(403, 'access denied');
    final (:source, :query) = _parse(uri);
    if (source == 'keyed-fixture' && !session.canUseKeyedFixture) {
      throw const _Refused(403, 'access denied');
    }
    final adapter = source == 'fixture' ? fixture : keyedFixture;
    if (adapter == null) throw const _Refused(503, 'provider disabled');
    return _snapshot(source, query, await adapter.read(query, session, now()));
  }

  Future<Map<String, Object?>> readFlights(Uri uri, Session session) async {
    if (!session.canViewFlights) throw const _Refused(403, 'access denied');
    // The operator sets the area, so the phone has nothing to send.
    if (uri.hasQuery) throw const FormatException();
    if (flights == null) throw const _Refused(503, 'provider disabled');
    // The feed limits its own provider reads.
    users.charge(session.user, now(), newRead: false);
    return flights.read();
  }

  final routes = {'/v1/aircraft': readReplay, '/v1/flights': readFlights};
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
      final read = routes[request.uri.path];
      if (headerSize(headers) > 4096) {
        error(431, 'headers too large');
      } else if (headers[HttpHeaders.hostHeader]?.join(',') !=
          '127.0.0.1:${server.port}') {
        error(400, 'invalid request');
      } else if (request.method != 'GET') {
        response.headers.set(HttpHeaders.allowHeader, 'GET');
        error(405, 'method not allowed');
      } else if (read == null) {
        error(404, 'not found');
      } else if (request.contentLength > 0 ||
          request.headers.chunkedTransferEncoding ||
          request.uri.query.length > 256) {
        error(400, 'invalid request');
      } else if (session == null) {
        invalid.charge('unauthorized', now(), newRead: false);
        response.headers.set(HttpHeaders.wwwAuthenticateHeader, 'Bearer');
        error(401, 'session required');
      } else {
        final result = await read(request.uri, session);
        if (authenticate(headers, sessions, now()) != session) {
          response.headers.set(HttpHeaders.wwwAuthenticateHeader, 'Bearer');
          error(401, 'session required');
        } else {
          response.write(jsonEncode(result));
        }
      }
    } on _Refused catch (refusal) {
      error(refusal.status, refusal.message);
    } on QuotaExceeded catch (limit) {
      response.headers.set(HttpHeaders.retryAfterHeader, limit.retrySeconds);
      error(429, 'rate limited');
    } on FeedUnavailable catch (feed) {
      response.headers.set(HttpHeaders.retryAfterHeader, feed.retrySeconds);
      error(503, 'provider unavailable');
    } on TimeoutException {
      error(504, 'provider timed out');
    } on FormatException {
      error(400, 'invalid request');
    } catch (_) {
      error(502, 'provider unavailable');
    }
    try {
      await response.close();
    } on IOException {
      // The client closed the connection before the response was delivered.
    }
  });
  return server;
}
