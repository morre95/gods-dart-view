import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gods_dart_view/data/gateway.dart';
import 'package:gods_dart_view/data/provider_settings.dart';
import 'package:gods_dart_view/layers/flights.dart';

import 'flight_fixture.dart';
import 'replay_fixture.dart';

class Pending<T> implements ServiceRequest<T> {
  final answer = Completer<T>();
  bool cancelled = false;

  @override
  Future<T> run() => answer.future;

  @override
  void cancel() => cancelled = true;
}

void main() {
  final first = 'a' * 32;
  final second = 'b' * 32;
  const own = ServiceMode.selfHosted;
  const shared = ServiceMode.shared;
  final a = Destination.tryParse(own, 'https://a.example')!;
  final b = Destination.tryParse(shared, 'https://b.example:8443/')!;

  test('only explicit HTTPS origins or a debug self-hosted loopback port', () {
    expect(b.origin.toString(), 'https://b.example:8443');
    expect(
      Destination.tryParse(own, 'https://A.EXAMPLE:443/')!.origin,
      a.origin,
    );
    for (final value in [
      '',
      'a.example',
      'https://',
      'http://a.example',
      'http://127.0.0.1',
      'https://a.example/path/..',
      'https://a.example/?',
      'https://a.example#',
      'https://u:p@a.example',
      'https://@a.example',
      'https://a.example%2fb',
      'https://a.example\\b',
      'https://a.example:',
      'https://a.example:0',
      'https://a.example:65536',
      'https://a..example',
      'https://-a.example',
      'https://1.2.3.400',
      'https://a.example\n',
      'http://localhost:8787',
      'http://127.0.0.1.example:8787',
      'http://127.0.0.1:8787/?x=1',
    ]) {
      expect(
        Destination.tryParse(own, value, allowLoopback: true),
        isNull,
        reason: value,
      );
    }
    const local = 'http://127.0.0.1:8787';
    expect(Destination.tryParse(own, local), isNull);
    expect(Destination.tryParse(shared, local, allowLoopback: true), isNull);
    expect(Destination.tryParse(own, local, allowLoopback: true), isNotNull);
  });

  test('disconnect closes the socket while a reply is pending', () async {
    final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(server.close);
    final dest = Destination.tryParse(
      own,
      'http://127.0.0.1:${server.port}',
      allowLoopback: true,
    )!;
    final settings = ProviderSettings();
    addTearDown(settings.disconnect);
    final pending = settings.testConnection(dest, first);
    final socket = await server.first;
    addTearDown(socket.destroy);
    final received = Completer<void>();
    final closed = Completer<void>();
    socket.listen((_) {
      if (!received.isCompleted) received.complete();
    }, onDone: closed.complete);
    await received.future;
    settings.disconnect();
    await closed.future.timeout(const Duration(seconds: 2));
    expect(await pending, isFalse);
    expect(settings.enable, throwsStateError);
  });

  test(
    'refused, incompatible and redirected probes cannot enable a service',
    () async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => server.close(force: true));
      final dest = Destination.tryParse(
        own,
        'http://127.0.0.1:${server.port}',
        allowLoopback: true,
      )!;
      final settings = ProviderSettings();
      addTearDown(settings.disconnect);
      var calls = 0;
      server.listen((request) {
        expect(request.headers.value('authorization'), 'Bearer $first');
        expect(request.uri.path, '/v1/aircraft');
        final response = request.response;
        response.statusCode = [401, 403, 302, 200, 200][calls++];
        response.headers.contentType = ContentType.json;
        if (response.statusCode == 302) {
          response.headers.set('location', '/redirect');
        }
        response.write(
          jsonEncode({...replayFixture(), if (calls == 4) 'version': 2}),
        );
        response.close();
      });
      for (final error in [
        isA<ServiceRefused>(),
        isA<ServiceRefused>(),
        isA<HttpException>(),
        isA<FormatException>(),
      ]) {
        await expectLater(settings.testConnection(dest, first), throwsA(error));
        expect(settings.active, isNull);
        expect(settings.enable, throwsStateError);
      }
      expect(await settings.testConnection(dest, first), isTrue);
      expect(settings.active, isNull);
      settings.discardTest();
      expect(settings.enable, throwsStateError);
      expect(calls, 5);
    },
  );

  test(
    'switching binds the new session only after a successful test',
    () async {
      final requests = <(Uri, String)>[];
      final pending = <Pending<ReplaySnapshot>>[];
      final settings = ProviderSettings(
        request: (dest, code) {
          requests.add((dest.origin, code));
          final call = Pending<ReplaySnapshot>();
          pending.add(call);
          return call;
        },
      );
      final snapshot = ReplaySnapshot.parse(replayFixture());
      expect(await settings.load(), isNull);
      await expectLater(
        settings.testConnection(a, 'bad'),
        throwsFormatException,
      );
      expect(requests, isEmpty);
      final check = settings.testConnection(a, first);
      pending.last.answer.complete(snapshot);
      expect(await check, isTrue);
      expect(settings.active, isNull);
      settings.enable();
      expect(settings.active, a);
      await expectLater(
        settings.testConnection(b, first),
        throwsFormatException,
      );
      expect(requests, [(a.origin, first)]);
      final late = settings.load();
      final old = pending.last;
      final replace = settings.testConnection(b, second);
      expect(old.cancelled, isTrue);
      pending.last.answer.complete(snapshot);
      expect(await replace, isTrue);
      expect(settings.active, a);
      settings.enable();
      expect(settings.active, b);
      old.answer.complete(snapshot);
      expect(await late, isNull);
      final playback = settings.load();
      pending.last.answer.complete(snapshot);
      expect(await playback, snapshot);
      expect(requests, [
        (a.origin, first),
        (a.origin, first),
        (b.origin, second),
        (b.origin, second),
      ]);
      final last = settings.load();
      settings.disconnect();
      expect(pending.last.cancelled, isTrue);
      pending.last.answer.complete(snapshot);
      expect(await last, isNull);
      expect(settings.active, isNull);
      expect(await settings.load(), isNull);
      expect(settings.enable, throwsStateError);
      expect(requests, hasLength(5));
    },
  );

  test('cancelled probes and their late failures cannot change the selected service', () async {
    final calls = <Pending<ReplaySnapshot>>[];
    final settings = ProviderSettings(
      request: (_, _) {
        final call = Pending<ReplaySnapshot>();
        calls.add(call);
        return call;
      },
    );
    final old = settings.testConnection(a, first);
    final next = settings.testConnection(b, second);
    expect(calls.first.cancelled, isTrue);
    calls.last.answer.complete(ReplaySnapshot.parse(replayFixture()));
    expect(await next, isTrue);
    calls.first.answer.completeError(const ServiceRefused(401));
    expect(await old, isFalse);
    settings.enable();
    expect(settings.active, b);
    final last = settings.testConnection(a, first);
    settings.disconnect();
    calls.last.answer.complete(ReplaySnapshot.parse(replayFixture()));
    expect(await last, isFalse);
    expect(settings.enable, throwsStateError);
  });

  test('live flights use the active session and end with it', () async {
    final requests = <(Uri, String)>[];
    final calls = <Pending<FlightReport>>[];
    final settings = ProviderSettings(
      request: (_, _) =>
          Pending()..answer.complete(ReplaySnapshot.parse(replayFixture())),
      flights: (dest, code) {
        requests.add((dest.origin, code));
        final call = Pending<FlightReport>();
        calls.add(call);
        return call;
      },
    );
    final report = parseFlights(flightReport(), observedAt);
    expect(await settings.loadFlights(), isNull);
    expect(requests, isEmpty);
    await settings.testConnection(a, first);
    settings.enable();
    final current = settings.loadFlights();
    // Playing the replay must not interrupt the live report.
    await settings.load();
    expect(calls.single.cancelled, isFalse);
    calls.single.answer.complete(report);
    expect(await current, report);
    final late = settings.loadFlights();
    await settings.testConnection(b, second);
    settings.enable();
    expect(calls.last.cancelled, isTrue);
    calls.last.answer.complete(report);
    expect(await late, isNull);
    final last = settings.loadFlights();
    settings.disconnect();
    expect(calls.last.cancelled, isTrue);
    calls.last.answer.completeError(const ServiceRefused(401));
    expect(await last, isNull);
    expect(requests, [
      (a.origin, first),
      (a.origin, first),
      (b.origin, second),
    ]);
  });
}
