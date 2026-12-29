import 'dart:convert';
import 'dart:io';

import 'package:gdv_service/access.dart';
import 'package:gdv_service/snapshots.dart';
import 'package:test/test.dart';

void main() {
  const route = '/v1/aircraft?provider=fixture';
  const pacific = '$route&west=160&south=40&east=-160&north=60';
  late HttpServer server;
  late HttpClient client;

  setUp(() async {
    server = await serve(
      port: 0,
      sessions: {
        'a' * 32: Session(
          user: 'test',
          expires: DateTime.now().add(const Duration(minutes: 1)),
        ),
      },
    );
    client = HttpClient()..findProxy = null;
  });
  tearDown(() async {
    client.close(force: true);
    await server.close(force: true);
  });

  Future<Map<String, dynamic>> request(
    String path, {
    String method = 'GET',
    int status = 200,
    String? body,
  }) async {
    final url = Uri.parse('http://127.0.0.1:${server.port}$path');
    final req = await client.openUrl(method, url);
    req.headers.set('authorization', 'Bearer ${'a' * 32}');
    if (body != null) {
      req.contentLength = utf8.encode(body).length;
      req.write(body);
    }
    final res = await req.close();
    expect(res.statusCode, status, reason: path);
    expect(res.headers.contentType?.mimeType, 'application/json');
    return jsonDecode(await res.transform(utf8.decoder).join());
  }

  test(
    'returns a versioned replay across the date line, in time order',
    () async {
      expect(server.address.isLoopback, isTrue);
      final data = await request(pacific);
      expect(data, {
        'version': 1,
        'source': 'fixture',
        'id': 'fixture:GDV02',
        'type': 'replay',
        'timestamp': DateTime.utc(2026, 1, 1, 2).millisecondsSinceEpoch,
        'revision': 1,
        'extent': [160, 40, -160, 60],
        'truncated': false,
        'rows': hasLength(9),
      });
      final rows = data['rows'] as List;
      expect(rows.first, [
        DateTime.utc(2026).millisecondsSinceEpoch,
        164,
        46,
        10800,
      ]);
      expect(rows.last, [data['timestamp'], -164, 49, 10800]);
      expect(
        rows.map((row) => row[0]),
        orderedEquals(List.generate(9, (i) => rows.first[0] + i * 900000)),
      );
    },
  );

  test(
    'filters both halves of a wrapped extent before applying one cap',
    () async {
      const box = '$route&west=175&south=40&east=-175&north=60';
      final data = await request('$box&limit=2');
      expect(data['truncated'], isTrue);
      expect((data['rows'] as List).map((row) => row[1]), [176, -180]);
      final full = await request('$box&limit=3');
      expect(full['truncated'], isFalse);
      expect((full['rows'] as List).last[1], -176);
    },
  );

  test(
    'uses inclusive edges and clips latitude as well as longitude',
    () async {
      final data = await request('$route&west=164&south=45&east=176&north=46');
      expect(data['rows'], hasLength(1));
      expect(data['rows'][0][1], 164);
      final seam = await request('$route&west=179&south=40&east=180&north=60');
      expect(seam['rows'][0][1], -180);
    },
  );

  test('returns an empty replay outside the route', () async {
    final data = await request('$route&west=0&south=0&east=10&north=10');
    expect(data['rows'], isEmpty);
    expect(data['truncated'], isFalse);
    expect(data['extent'], [0, 0, 10, 10]);
  });

  test(
    'rejects invalid areas, limits, providers, URLs and duplicate keys',
    () async {
      for (final path in [
        '/v1/aircraft',
        route,
        pacific.replaceFirst('fixture', 'unknown'),
        pacific.replaceFirst('fixture', 'https%3A%2F%2Fexample.org'),
        '$pacific&url=https://example.org',
        '$pacific&limit=${'0' * 256}1',
        '$pacific&west=170',
        '$pacific&provider=fixture',
        for (final limit in ['0', '-1', '1.5', '10', '99999999', ''])
          '$pacific&limit=$limit',
        for (final west in ['NaN', 'Infinity', '181', '-160', '-150', ''])
          pacific.replaceFirst('west=160', 'west=$west'),
        pacific.replaceFirst('south=40', 'south=61'),
        pacific.replaceFirst('south=40', 'south=60'),
        pacific.replaceFirst('north=60', 'north=91'),
        pacific.replaceFirst('north=60', 'north=80'),
      ]) {
        final result = await request(path, status: 400);
        expect(result, {'error': 'invalid request'});
      }
      await request('/v2/aircraft', status: 404);
      await request(pacific, method: 'POST', status: 405);
      await request(pacific, body: 'url=https://example.org', status: 400);
    },
  );
}
