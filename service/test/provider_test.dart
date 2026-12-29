import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:gdv_service/access.dart';
import 'package:gdv_service/budget.dart';
import 'package:gdv_service/provider.dart';
import 'package:gdv_service/snapshots.dart';
import 'package:test/test.dart';

void main() {
  final start = DateTime.utc(2026, 12, 29);
  Session user(String name, [String? scope]) => Session(
    user: name,
    publicScope: scope,
    expires: start.add(const Duration(hours: 1)),
  );
  final alice = user('alice', 'public');
  final bob = user('bob', 'public');
  const box = (west: 160.0, south: 40.0, east: -160.0, north: 60.0, limit: 9);

  test('rechecks each session before handing out a shared HTTP result', () async {
    final sessions = {'a' * 32: alice, 'b' * 32: bob};
    final release = Completer<void>();
    var reads = 0;
    final server = await serve(
      port: 0,
      sessions: sessions,
      now: () => start,
      provider: ReplayProvider(
        budget: Budget(perUser: 1),
        load: (query, session) async {
          reads++;
          await release.future;
          return loadFixture(query, session);
        },
      ),
    );
    final client = HttpClient()..findProxy = null;
    addTearDown(() async {
      client.close(force: true);
      await server.close(force: true);
    });
    Future<int> request(String key) async {
      final req = await client.getUrl(
        Uri.parse(
          'http://127.0.0.1:${server.port}/v1/aircraft?provider=fixture&west=160&south=40&east=-160&north=60',
        ),
      );
      req.headers.set('authorization', 'Bearer ${key * 32}');
      final res = await req.close();
      await res.drain<void>();
      return res.statusCode;
    }

    // A second request per user gets 429 only once their first has joined.
    final results = <Future<List<int>>>[];
    for (final key in ['a', 'b']) {
      final pair = [request(key), request(key)];
      expect(await Future.any(pair), 429);
      results.add(Future.wait(pair));
    }
    sessions.remove('b' * 32);
    release.complete();
    expect(await results.first, unorderedEquals([200, 429]));
    expect(await results.last, unorderedEquals([401, 429]));
    expect(reads, 1);
  });

  test('only equal, simultaneous public requests with the same rights share a read', () async {
    var calls = 0;
    final gate = Completer<void>();
    final provider = ReplayProvider(
      load: (query, session) async {
        calls++;
        await gate.future;
        return [];
      },
    );
    final results = [
      provider.read(box, alice, start),
      provider.read(box, bob, start),
      provider.read(box, user('carol', 'other'), start),
      provider.read(box, user('private1'), start),
      provider.read(box, user('private2'), start),
      provider.read(
        (west: 160.0, south: 40.0, east: -160.0, north: 60.0, limit: 1),
        alice,
        start,
      ),
    ];
    gate.complete();
    await Future.wait(results);
    expect(calls, 5);
    await provider.read(box, alice, start);
    expect(calls, 6);
  });

  test('each user pays for a shared request and a coalesced read costs one shared slot', () async {
    final provider = ReplayProvider(budget: Budget(perUser: 1, shared: 2));
    await Future.wait([
      provider.read(box, alice, start),
      provider.read(box, bob, start),
    ]);
    for (final name in ['alice', 'bob']) {
      await expectLater(
        provider.read(box, user(name), start),
        throwsA(isA<QuotaExceeded>()),
      );
    }
    await provider.read(box, user('third'), start);
    await expectLater(
      provider.read(box, user('fourth'), start),
      throwsA(isA<QuotaExceeded>()),
    );
    await provider.read(box, alice, start.add(const Duration(minutes: 1)));
  });

  test('provider failures are redacted, timeouts release the slot and 429 carries a retry time', () async {
    var calls = 0;
    var now = start;
    final server = await serve(
      port: 0,
      sessions: {'a' * 32: alice},
      now: () => now,
      provider: ReplayProvider(
        timeout: const Duration(milliseconds: 50),
        budget: Budget(perUser: 3, shared: 3),
        load: (query, session) async {
          calls++;
          if (calls == 1) throw StateError('sensitive provider detail');
          if (calls == 2) await Completer<void>().future;
          return loadFixture(query, session);
        },
      ),
    );
    final client = HttpClient()..findProxy = null;
    addTearDown(() async {
      client.close(force: true);
      await server.close(force: true);
    });
    Future<void> check(int status) async {
      final req = await client.getUrl(
        Uri.parse(
          'http://127.0.0.1:${server.port}/v1/aircraft?provider=fixture&west=160&south=40&east=-160&north=60',
        ),
      );
      req.headers.set('authorization', 'Bearer ${'a' * 32}');
      final res = await req.close();
      final body = await res.transform(utf8.decoder).join();
      expect(res.statusCode, status);
      expect(body, isNot(contains('sensitive provider detail')));
      if (status == 429) expect(res.headers.value('retry-after'), '48');
    }

    await check(502);
    await check(504);
    await check(200);
    now = start.add(const Duration(seconds: 12));
    await check(429);
    expect(calls, 3);
    now = start.add(const Duration(minutes: 1));
    await check(200);
  });
}
