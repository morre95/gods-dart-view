import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:gdv_service/access.dart';
import 'package:gdv_service/provider.dart';
import 'package:gdv_service/snapshots.dart';
import 'package:test/test.dart';

void main() {
  final primary = 'a' * 32;
  final guest = 'b' * 32;
  final key = 'c' * 32;
  late HttpClient client;

  setUp(() {
    client = HttpClient()..findProxy = null;
    addTearDown(() => client.close(force: true));
  });

  Future<Map<String, dynamic>> request(
    int port,
    String code, {
    String source = 'fixture',
    int status = 200,
  }) async {
    final req = await client.getUrl(
      Uri.parse(
        'http://127.0.0.1:$port/v1/aircraft?provider=$source'
        '&west=160&south=40&east=-160&north=60&limit=9',
      ),
    );
    req.headers.set('authorization', 'Bearer $code');
    final res = await req.close();
    final body = await res.transform(utf8.decoder).join();
    expect(res.statusCode, status);
    expect(res.headers.value('cache-control'), 'no-store');
    if (status == 429) {
      expect(
        int.parse(res.headers.value('retry-after')!),
        inInclusiveRange(1, 60),
      );
    }
    for (final secret in [primary, guest, key]) {
      expect(body, isNot(contains(secret)));
    }
    final data = jsonDecode(body) as Map<String, dynamic>;
    expect(data.containsKey('rows'), status == 200);
    return data;
  }

  test(
    'simultaneous private requests receive only their own positions',
    () async {
      final expires = DateTime.now().add(const Duration(minutes: 15));
      final bothReading = Completer<void>();
      final readers = <String>{};
      final server = await serve(
        port: 0,
        sessions: {
          primary: Session(user: 'alice', expires: expires),
          guest: Session(user: 'bob', expires: expires),
        },
        provider: ReplayProvider(
          load: (query, session) async {
            readers.add(session.user);
            if (readers.length == 2) bothReading.complete();
            await bothReading.future;
            final flight = await loadFixture(query, session);
            return [session.user == 'alice' ? flight.first : flight.last];
          },
        ),
      );
      addTearDown(() => server.close(force: true));
      final results = await Future.wait([
        request(server.port, primary),
        request(server.port, guest),
      ]);
      expect(results.first['rows'], [
        [1767225600000, 164, 46, 10800],
      ]);
      expect(results.last['rows'], [
        [1767232800000, -164, 49, 10800],
      ]);
    },
  );

  test(
    'launcher isolates guest rights and quotas under one read cap',
    () async {
      final socket = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      final port = socket.port;
      await socket.close();
      final process = await Process.start(
        Platform.resolvedExecutable,
        ['bin/server.dart'],
        includeParentEnvironment: false,
        environment: {
          'GDV_PORT': '$port',
          'GDV_REPLAY_SESSION': primary,
          'GDV_GUEST_SESSION': guest,
          'GDV_KEYED_FIXTURE_KEY': key,
          'GDV_USER_LIMIT': '2',
          'GDV_READ_LIMIT': '3',
        },
      );
      final errors = process.stderr.transform(utf8.decoder).join();
      final lines = process.stdout
          .transform(utf8.decoder)
          .transform(const LineSplitter())
          .asBroadcastStream();
      final output = lines.join();
      addTearDown(() async {
        process.kill();
        await process.exitCode;
        final log = await output + await errors;
        for (final secret in [primary, guest, key]) {
          expect(log, isNot(contains(secret)));
        }
      });
      expect(
        await lines.first.timeout(const Duration(seconds: 10)),
        contains('http://127.0.0.1:$port'),
      );
      await request(port, guest, source: 'keyed-fixture', status: 403);
      final replay = await request(port, primary);
      expect(replay['id'], 'fixture:GDV02');
      expect(replay['rows'], hasLength(9));
      await request(port, primary, source: 'keyed-fixture');
      await request(port, primary, status: 429);
      expect(await request(port, guest), replay);
      // The guest has one request left but both adapters spent the read budget.
      await request(port, guest, status: 429);
    },
  );
}
