import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

void main() {
  final session = 'a' * 32;
  final key = 'b' * 32;
  final replacement = 'c' * 32;
  late Directory dir;
  late File config;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('gdv-launch-');
    config = File('${dir.path}/.env');
    addTearDown(() => dir.delete(recursive: true));
  });

  List<String> command() => ['bin/server.dart', '--env-file', config.path];

  test('invalid file fails closed without echoing lines or values', () async {
    await config.writeAsString('GDV_REPLAY_SESSION=$session\nUNKNOWN=$key');
    final result = await Process.run(
      Platform.resolvedExecutable,
      command(),
      includeParentEnvironment: false,
    );
    expect(result.exitCode, 64);
    expect(result.stdout, isEmpty);
    expect(result.stderr, isNot(contains(key)));
    expect(result.stderr, isNot(contains(session)));
    expect(result.stderr, contains('Invalid service configuration'));
  });

  test('add, rotate and remove the demo key without affecting the original fixture', () async {
    for (final demoKey in ['', key, replacement, '']) {
      final socket = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      final port = socket.port;
      await socket.close();
      await config.writeAsString(
        'GDV_PORT=$port\nGDV_USER_LIMIT=2\n'
        'GDV_REPLAY_SESSION=$session\nGDV_KEYED_FIXTURE_KEY=$demoKey\n',
      );
      final process = await Process.start(
        Platform.resolvedExecutable,
        command(),
        includeParentEnvironment: false,
      );
      final output = StringBuffer();
      final ready = Completer<bool>();
      final stdoutDone = process.stdout
          .transform(utf8.decoder)
          .transform(const LineSplitter())
          .forEach((line) {
            output.writeln(line);
            if (line.contains('http://127.0.0.1:$port') && !ready.isCompleted) {
              ready.complete(true);
            }
          });
      final stderrDone = process.stderr
          .transform(utf8.decoder)
          .forEach(output.write);
      final client = HttpClient()..findProxy = null;

      Future<void> check(String source, int status) async {
        final request = await client.getUrl(
          Uri.parse(
            'http://127.0.0.1:$port/v1/aircraft?provider=$source&west=160&south=40&east=-160&north=60',
          ),
        );
        request.headers.set('authorization', 'Bearer $session');
        final res = await request.close();
        final body = await res.transform(utf8.decoder).join();
        output.writeln(body);
        expect(res.statusCode, status);
        if (status == 200) {
          final data = jsonDecode(body);
          expect(data['type'], 'replay');
          expect(data['source'], source);
          expect(data['id'], '$source:GDV02');
          expect(data['rows'], hasLength(9));
        } else {
          expect(jsonDecode(body), isNot(contains('rows')));
        }
      }

      try {
        final started = await Future.any([
          ready.future,
          process.exitCode.then((_) => false),
        ]).timeout(const Duration(seconds: 10));
        expect(started, isTrue, reason: 'Launcher exited early');
        await check('keyed-fixture', demoKey.isEmpty ? 503 : 200);
        await check('fixture', 200);
        if (demoKey.isEmpty) await check('fixture', 200);
        await check('fixture', 429);
      } finally {
        client.close(force: true);
        process.kill();
        await process.exitCode;
        await Future.wait([stdoutDone, stderrDone]);
        for (final value in [session, key, replacement]) {
          expect(output.toString(), isNot(contains(value)));
        }
      }
    }
  });
}
