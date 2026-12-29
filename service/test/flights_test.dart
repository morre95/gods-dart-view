import 'dart:convert';
import 'dart:io';

import 'package:gdv_service/access.dart';
import 'package:gdv_service/aircraft.dart';
import 'package:gdv_service/budget.dart';
import 'package:gdv_service/snapshots.dart';
import 'package:test/test.dart';

void main() {
  const area = (lat: 60.32, lon: 24.96, radiusNm: 250);
  final viewer = 'a' * 32;
  final guest = 'b' * 32;
  late HttpClient client;
  late int reads;

  setUp(() {
    reads = 0;
    client = HttpClient()..findProxy = null;
    addTearDown(() => client.close(force: true));
  });

  Future<int> start({
    Future<String> Function()? provider,
    bool enabled = true,
    int perUser = 12,
  }) async {
    final expires = DateTime.now().add(const Duration(minutes: 15));
    final budget = Budget(perUser: perUser);
    final server = await serve(
      port: 0,
      sessions: {
        viewer: Session(user: 'viewer', expires: expires, canViewFlights: true),
        guest: Session(user: 'guest', expires: expires),
      },
      budget: budget,
      flights: enabled
          ? AircraftFeed(
              area,
              fetch: (_) {
                reads++;
                return provider?.call() ??
                    Future.value(
                      jsonEncode({
                        'now': DateTime.now().millisecondsSinceEpoch,
                        'ac': [
                          {
                            'hex': '4600aa',
                            'lat': 60.1,
                            'lon': 24.5,
                            'seen_pos': 1,
                          },
                        ],
                      }),
                    );
              },
            )
          : null,
    );
    addTearDown(() => server.close(force: true));
    return server.port;
  }

  Future<({int status, String? retry, Map<String, dynamic> body})> get(
    int port, {
    String? code,
    String path = '/v1/flights',
  }) async {
    final request = await client.getUrl(
      Uri.parse('http://127.0.0.1:$port$path'),
    );
    request.headers.set('authorization', 'Bearer ${code ?? viewer}');
    final response = await request.close();
    final body = await response.transform(utf8.decoder).join();
    expect(response.headers.value('cache-control'), 'no-store');
    return (
      status: response.statusCode,
      retry: response.headers.value('retry-after'),
      body: jsonDecode(body) as Map<String, dynamic>,
    );
  }

  test('serves the live report for the configured area', () async {
    final reply = await get(await start());
    expect(reply.status, 200);
    expect(reply.body['type'], 'observed');
    expect(reply.body['area'], [60.32, 24.96, 250]);
    expect(reply.body['delayed'], isFalse);
    expect((reply.body['rows'] as List).single['id'], 'adsb.lol:4600aa');
  });

  test('refuses users without permission before asking the provider', () async {
    final port = await start();
    expect((await get(port, code: guest)).status, 403);
    expect((await get(port, code: 'c' * 32)).status, 401);
    expect(reads, 0);
  });

  test('accepts no location or other parameter from the phone', () async {
    final port = await start();
    for (final query in ['?lat=1&lon=1', '?provider=fixture', '?']) {
      expect((await get(port, path: '/v1/flights$query')).status, 400);
    }
    expect(reads, 0);
  });

  test('reports a disabled feed without a retry time', () async {
    final reply = await get(await start(enabled: false));
    expect(reply.status, 503);
    expect(reply.retry, isNull);
  });

  test('asks the phone to wait when no report exists yet', () async {
    final port = await start(
      provider: () => throw const ProviderLimited(Duration(minutes: 10)),
    );
    final reply = await get(port);
    expect(reply.status, 503);
    expect(int.parse(reply.retry!), inInclusiveRange(590, 600));
    expect(reply.body, isNot(contains('rows')));
  });

  test(
    'counts live reports against the same user quota as the replay',
    () async {
      final port = await start(perUser: 2);
      expect((await get(port)).status, 200);
      expect((await get(port)).status, 200);
      final reply = await get(port);
      expect(reply.status, 429);
      expect(int.parse(reply.retry!), inInclusiveRange(1, 60));
      expect(reads, 1);
    },
  );
}
