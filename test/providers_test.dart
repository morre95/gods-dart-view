import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:gods_dart_view/data/gateway.dart';
import 'package:gods_dart_view/globe/view.dart';
import 'package:gods_dart_view/main.dart';
import 'package:material_ui/material_ui.dart';

import 'feed_fixture.dart';
import 'replay_fixture.dart';

class _Request implements ReplayRequest {
  _Request(this.reply);
  final Future<ReplaySnapshot> Function() reply;
  bool cancelled = false;
  @override
  Future<ReplaySnapshot> run() => reply();
  @override
  void cancel() => cancelled = true;
}

Future<void> tap(WidgetTester tester, Finder target) async {
  await tester.ensureVisible(target);
  await tester.pump();
  await tester.tap(target);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
}

Future<void> enter(WidgetTester tester, int index, String value) async {
  final field = find.byType(TextField).at(index);
  await tester.ensureVisible(field);
  await tester.enterText(field, value);
  await tester.pump();
}

void main() {
  const host = 'https://one.example';
  const other = 'https://two.example:9443';
  final first = 'a' * 32;
  final second = 'b' * 32;
  final snapshot = ReplaySnapshot.parse(replayFixture());

  testWidgets('test, enable, change and disconnect without touching USGS', (
    tester,
  ) async {
    final calls = <(String, String)>[];
    var quakes = 0;
    await tester.pumpWidget(
      MainApp(
        load: () async {
          quakes++;
          return fixture(generated: DateTime.now());
        },
        replayRequest: (destination, code) => _Request(() async {
          calls.add((destination.origin.toString(), code));
          return snapshot;
        }),
      ),
    );
    await tester.pump();
    final track = tester.widget<GlobeView>(find.byType(GlobeView)).replay!;
    expect(find.text('Play service replay'), findsNothing);
    await tap(tester, find.byTooltip('Settings'));
    expect(find.text('Data providers'), findsOneWidget);
    expect(find.textContaining('USGS'), findsWidgets);
    await tap(tester, find.text('Self-hosted'));
    await enter(tester, 0, host);
    expect(
      tester.widget<TextField>(find.byType(TextField).last).obscureText,
      isTrue,
    );
    await enter(tester, 1, first);
    expect(find.text('Enable service'), findsNothing);
    expect(calls, isEmpty);
    await tap(tester, find.text('Test connection'));
    expect(find.textContaining('Compatible'), findsOneWidget);
    expect(track.snapshot, isNull);
    await enter(tester, 0, other);
    expect(find.text('Enable service'), findsNothing);
    expect(
      tester.widget<TextField>(find.byType(TextField).last).controller!.text,
      isEmpty,
    );
    await enter(tester, 0, host);
    await enter(tester, 1, first);
    await tap(tester, find.text('Test connection'));
    await tap(tester, find.text('Enable service'));
    await tap(tester, find.text('Play service replay'));
    expect(track.snapshot, snapshot);
    await tap(tester, find.text('Simulated replay · GDV 02'));
    expect(find.textContaining(host), findsOneWidget);
    expect(find.textContaining('Local fixture'), findsNothing);
    await tester.binding.handlePopRoute();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tap(tester, find.byTooltip('Settings'));
    expect(find.textContaining(host), findsOneWidget);
    await tap(tester, find.text('Change service'));
    await tap(tester, find.text('Shared service'));
    await enter(tester, 0, other);
    await enter(tester, 1, first);
    await tap(tester, find.text('Test connection'));
    expect(find.text('Enable service'), findsNothing);
    expect(track.snapshot, snapshot);
    await enter(tester, 1, second);
    await tap(tester, find.text('Test connection'));
    await tap(tester, find.text('Enable service'));
    expect(track.snapshot, isNull);
    await tap(tester, find.text('Play service replay'));
    expect(track.snapshot, snapshot);
    await tap(tester, find.byTooltip('Settings'));
    await tap(tester, find.text('Disconnect'));
    expect(find.text('Play service replay'), findsNothing);
    expect(track.snapshot, isNull);
    expect(track.visible, isFalse);
    await tap(tester, find.byTooltip('Refresh earthquakes'));
    expect(quakes, 2);
    expect(find.textContaining('1 event'), findsOneWidget);
    await tap(tester, find.byTooltip('Play sample flight'));
    expect(find.text('Simulated flight · GDV 01'), findsOneWidget);
    expect(calls, [
      (host, first),
      (host, first),
      (host, first),
      (other, second),
      (other, second),
    ]);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('a shared quota blocks only the tested session', (tester) async {
    final calls = <(String, String)>[];
    var quakes = 0;
    await tester.pumpWidget(
      MainApp(
        load: () async {
          quakes++;
          return fixture(generated: DateTime.now());
        },
        replayRequest: (destination, code) => _Request(() async {
          calls.add((destination.origin.toString(), code));
          if (code == first) throw const ReplayRefused(429, retrySeconds: 60);
          return snapshot;
        }),
      ),
    );
    await tap(tester, find.byTooltip('Settings'));
    await tap(tester, find.text('Shared service'));
    await enter(tester, 0, other);
    await enter(tester, 1, first);
    await tap(tester, find.text('Test connection'));
    expect(find.text('Rate limited · Please wait'), findsOneWidget);
    await tap(tester, find.text('Test connection'));
    await enter(tester, 1, second);
    expect(calls, [(other, first)]);
    await tap(tester, find.text('Test connection'));
    expect(find.text('Enable service'), findsOneWidget);
    await tap(tester, find.text('Enable service'));
    await tap(tester, find.text('Play service replay'));
    await tap(tester, find.byTooltip('Refresh earthquakes'));
    expect(quakes, 2);
    expect(calls, [(other, first), (other, second), (other, second)]);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'a shared outage and a late self-hosted replay cannot reroute the layer',
    (tester) async {
      final old = Completer<ReplaySnapshot>();
      final calls = <(String, String)>[];
      var quakes = 0;
      await tester.pumpWidget(
        MainApp(
          load: () async {
            quakes++;
            return fixture(generated: DateTime.now());
          },
          replayRequest: (destination, code) => _Request(() async {
            calls.add((destination.origin.toString(), code));
            if (calls.length == 2) return old.future;
            if (calls.length == 4) throw TimeoutException('shared outage');
            return snapshot;
          }),
        ),
      );
      final track = tester.widget<GlobeView>(find.byType(GlobeView)).replay!;
      await tap(tester, find.byTooltip('Settings'));
      await tap(tester, find.text('Self-hosted'));
      await enter(tester, 0, host);
      await enter(tester, 1, first);
      await tap(tester, find.text('Test connection'));
      await tap(tester, find.text('Enable service'));
      await tap(tester, find.text('Play service replay'));
      expect(find.text('Loading replay…'), findsOneWidget);
      await tap(tester, find.byTooltip('Settings'));
      await tap(tester, find.text('Change service'));
      await tap(tester, find.text('Shared service'));
      await enter(tester, 0, other);
      await enter(tester, 1, second);
      expect(calls, [(host, first), (host, first)]);
      await tap(tester, find.text('Test connection'));
      await tap(tester, find.text('Enable service'));
      await tap(tester, find.text('Play service replay'));
      await tap(tester, find.byTooltip('Refresh earthquakes'));
      expect(quakes, 2);
      expect(find.textContaining('1 event'), findsOneWidget);
      expect(track.visible, isFalse);
      expect(calls, [
        (host, first),
        (host, first),
        (other, second),
        (other, second),
      ]);
      await tap(tester, find.text('Service unavailable · Retry'));
      expect(track.snapshot, snapshot);
      old.complete(ReplaySnapshot.parse({...replayFixture(), 'revision': 2}));
      await tester.pump();
      expect(track.snapshot, snapshot);
      expect(calls, hasLength(5));
      expect(calls.last, (other, second));
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('a failed or cancelled test cannot enable a connection', (
    tester,
  ) async {
    final pending = Completer<ReplaySnapshot>();
    late _Request request;
    var calls = 0;
    await tester.pumpWidget(
      MainApp(
        sample: true,
        replayRequest: (_, _) => request = _Request(() async {
          if (calls++ == 0) throw const ReplayRefused(401);
          return pending.future;
        }),
      ),
    );
    await tap(tester, find.byTooltip('Settings'));
    await tap(tester, find.text('Self-hosted'));
    await enter(tester, 0, 'http://one.example');
    expect(
      tester
          .widget<FilledButton>(
            find.widgetWithText(FilledButton, 'Test connection'),
          )
          .onPressed,
      isNull,
    );
    await enter(tester, 0, host);
    await enter(tester, 1, first);
    await tap(tester, find.text('Test connection'));
    expect(find.textContaining('expired or invalid'), findsOneWidget);
    expect(find.text('Enable service'), findsNothing);
    await tap(tester, find.text('Test connection'));
    await tester.binding.handlePopRoute();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(request.cancelled, isTrue);
    pending.complete(snapshot);
    await tester.pump();
    expect(find.text('Play service replay'), findsNothing);
    expect(calls, 2);
  });

  testWidgets('expired playback opens Settings without resending the code', (
    tester,
  ) async {
    var calls = 0;
    await tester.pumpWidget(
      MainApp(
        sample: true,
        replayRequest: (_, _) => _Request(() async {
          if (calls++ > 0) throw const ReplayRefused(401);
          return snapshot;
        }),
      ),
    );
    await tap(tester, find.byTooltip('Settings'));
    await tap(tester, find.text('Self-hosted'));
    await enter(tester, 0, host);
    await enter(tester, 1, first);
    await tap(tester, find.text('Test connection'));
    await tap(tester, find.text('Enable service'));
    await tap(tester, find.text('Play service replay'));
    await tap(tester, find.textContaining('Session expired'));
    expect(calls, 2);
    expect(find.text('Change service'), findsOneWidget);
  });

  testWidgets(
    'large text, direct feed selection and offline mode stay usable',
    (tester) async {
      tester.view.physicalSize = const Size(340, 700);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpWidget(
        MainApp(
          sample: true,
          load: () async => fixture(generated: DateTime.now()),
        ),
      );
      await tap(tester, find.byTooltip('Settings'));
      await tap(tester, find.text('Shared service'));
      await enter(tester, 0, other);
      await tap(tester, find.text('Use USGS data'));
      expect(find.textContaining('1 event'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
