import 'dart:convert';
import 'dart:io';

import 'package:gdv_service/access.dart';
import 'package:gdv_service/snapshots.dart';
import 'package:test/test.dart';

void main() {
  final token = 'a' * 32;
  final other = 'b' * 32;
  final start = DateTime.utc(2026, 12, 29);
  late DateTime now;
  late HttpServer server;
  late HttpClient client;
  setUp(() async {
    now = start;
    server = await serve(
      port: 0,
      now: () => now,
      sessions: {
        token: Session(
          user: 'alice',
          expires: start.add(const Duration(minutes: 15)),
        ),
        other: Session(
          user: 'bob',
          expires: start.add(const Duration(hours: 1)),
          canReplay: false,
        ),
      },
    );
    client = HttpClient()..findProxy = null;
  });
  tearDown(() async {
    client.close(force: true);
    await server.close(force: true);
  });

  Future<void> check(
    int status, {
    String? auth,
    String? host,
    bool duplicate = false,
    int padding = 0,
  }) async {
    final req = await client.getUrl(
      Uri.parse(
        'http://127.0.0.1:${server.port}/v1/aircraft?provider=fixture&west=160&south=40&east=-160&north=60',
      ),
    );
    if (auth != null) req.headers.set('authorization', auth);
    if (duplicate) req.headers.add('authorization', 'Bearer $other');
    if (host != null) req.headers.set('host', host);
    if (padding > 0) req.headers.set('x-test', 'x' * padding);
    final res = await req.close();
    final body = await res.transform(utf8.decoder).join();
    expect(res.statusCode, status);
    expect(res.headers.value('cache-control'), 'no-store');
    expect(body, isNot(contains(token)));
    expect(body, isNot(contains(other)));
    expect((jsonDecode(body) as Map).containsKey('rows'), status == 200);
  }

  test('only one approved bearer for this resource is accepted', () async {
    await check(401);
    await check(401, auth: 'Bearer ${'c' * 32}');
    await check(401, auth: 'Basic $token');
    await check(401, auth: 'Bearer $token', duplicate: true);
    await check(403, auth: 'Bearer $other');
    await check(200, auth: 'Bearer $token');
    now = start.add(const Duration(minutes: 15));
    await check(401, auth: 'Bearer $token');
  });

  test(
    'rejects foreign hosts and excessive headers before serving a replay',
    () async {
      await check(400, auth: 'Bearer $token', host: 'example.org');
      await check(431, auth: 'Bearer $token', padding: 5000);
    },
  );

  test('invalid sessions cannot spend the approved user quota', () async {
    for (var i = 0; i < 10; i++) {
      await check(401);
    }
    await check(429);
    await check(200, auth: 'Bearer $token');
  });
}
