import 'dart:io';

import 'package:gdv_service/config.dart';
import 'package:test/test.dart';

void main() {
  final session = 'a' * 32;
  final key = 'b' * 32;
  final env = {'GDV_REPLAY_SESSION': session};

  test('the original environment-only launch needs no provider key', () async {
    final config = await ServiceConfig.load([], env);
    expect(config.port, 8787);
    expect(config.perUser, 12);
    expect(config.readLimit, 40);
    expect(config.guestSession, isNull);
    expect(config.keyedFixtureEnabled, isFalse);
    expect(config.sessionLength, const Duration(minutes: 15));
    expect(config.flightArea, isNull);
    await expectLater(ServiceConfig.load([], {}), throwsFormatException);
  });

  test('reads the live flight area and a longer session', () async {
    final config = await ServiceConfig.load([], {
      ...env,
      'GDV_FLIGHT_AREA': '60.32,-24.96,250',
      'GDV_SESSION_MINUTES': '480',
    });
    expect(config.flightArea, (lat: 60.32, lon: -24.96, radiusNm: 250));
    expect(config.sessionLength, const Duration(hours: 8));
  });

  test(
    'the checked-in example contains only empty secrets and safe defaults',
    () async {
      final lines = await File('.env.example').readAsLines();
      expect(lines.where((line) => line.isNotEmpty && !line.startsWith('#')), [
        'GDV_PORT=8787',
        'GDV_USER_LIMIT=12',
        'GDV_READ_LIMIT=40',
        'GDV_SESSION_MINUTES=15',
        'GDV_FLIGHT_AREA=',
        'GDV_REPLAY_SESSION=',
        'GDV_GUEST_SESSION=',
        'GDV_KEYED_FIXTURE_KEY=',
      ]);
      final config = await ServiceConfig.load([
        '--env-file',
        '.env.example',
      ], env);
      expect(config.keyedFixtureEnabled, isFalse);
      expect(config.guestSession, isNull);
      expect(config.flightArea, isNull);
    },
  );

  test(
    'loads an explicit file and honors empty environment overrides',
    () async {
      final dir = await Directory.systemTemp.createTemp('gdv-config-');
      addTearDown(() => dir.delete(recursive: true));
      final file = File('${dir.path}/.env');
      final guest = 'c' * 32;
      await file.writeAsString(
        '# local\r\nGDV_PORT=8788\r\nGDV_USER_LIMIT=1\r\n'
        'GDV_GUEST_SESSION=$guest\r\nGDV_READ_LIMIT=3\r\n'
        'GDV_REPLAY_SESSION=$session\r\nGDV_KEYED_FIXTURE_KEY=$key\r\n',
      );
      final args = ['--env-file', file.path];
      final config = await ServiceConfig.load(args, {});
      expect(config.port, 8788);
      expect(config.perUser, 1);
      expect(config.readLimit, 3);
      expect(config.guestSession, guest);
      expect(config.keyedFixtureEnabled, isTrue);
      expect(config.toString(), isNot(contains(key)));
      final removed = await ServiceConfig.load(args, {
        'GDV_KEYED_FIXTURE_KEY': '',
        'GDV_GUEST_SESSION': '',
        'GDV_PORT': '8790',
      });
      expect(removed.keyedFixtureEnabled, isFalse);
      expect(removed.guestSession, isNull);
      expect(removed.port, 8790);
      await expectLater(
        ServiceConfig.load(args, {'GDV_REPLAY_SESSION': ''}),
        throwsFormatException,
      );
    },
  );

  test(
    'invalid settings fail without revealing values or evaluating shell syntax',
    () async {
      final dir = await Directory.systemTemp.createTemp('gdv-invalid-');
      addTearDown(() => dir.delete(recursive: true));
      final file = File('${dir.path}/.env');
      for (final line in [
        'GDV_PORT=8788\nGDV_PORT=8789',
        'GDV_HOST=0.0.0.0',
        'GDV_PORT=65536',
        'GDV_PORT=0',
        'GDV_PORT=\$(echo 8787)',
        'GDV_USER_LIMIT=13',
        'GDV_USER_LIMIT=-1',
        'GDV_READ_LIMIT=0',
        'GDV_READ_LIMIT=41',
        'GDV_SESSION_MINUTES=0',
        'GDV_SESSION_MINUTES=481',
        'GDV_FLIGHT_AREA=60.32,24.96',
        'GDV_FLIGHT_AREA=91,24.96,250',
        'GDV_FLIGHT_AREA=60.32,181,250',
        'GDV_FLIGHT_AREA=60.32,24.96,251',
        'GDV_FLIGHT_AREA=60.32,24.96,0',
        'GDV_FLIGHT_AREA=NaN,24.96,250',
        'GDV_FLIGHT_AREA=https://a.example',
        'GDV_GUEST_SESSION=invalid',
        'GDV_GUEST_SESSION=$session',
        'GDV_GUEST_SESSION=$key\nGDV_KEYED_FIXTURE_KEY=$key',
        'export GDV_PORT=8788',
        '#${'x' * 4096}',
      ]) {
        await file.writeAsString('GDV_REPLAY_SESSION=$session\n$line');
        await expectLater(
          ServiceConfig.load(['--env-file', file.path], {}),
          throwsA(
            isA<FormatException>().having(
              (e) => e.toString(),
              'message',
              allOf(isNot(contains(session)), isNot(contains(key))),
            ),
          ),
        );
      }
      await expectLater(
        ServiceConfig.load(['--key', key], env),
        throwsFormatException,
      );
    },
  );

  test(
    'a malformed or reused demo key disables just the demo adapter',
    () async {
      for (final value in ['invalid', session, ' ']) {
        final config = await ServiceConfig.load([], {
          ...env,
          'GDV_KEYED_FIXTURE_KEY': value,
        });
        expect(config.keyedFixtureEnabled, isFalse);
      }
    },
  );
}
