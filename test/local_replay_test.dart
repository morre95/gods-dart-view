import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:gods_dart_view/data/gateway.dart';
import 'package:gods_dart_view/main.dart';
import 'package:material_ui/material_ui.dart';

import 'feed_fixture.dart';
import 'replay_fixture.dart';

Future<void> playLocal(
  WidgetTester tester, {
  String label = 'Play local replay',
}) async {
  await tester.tap(find.text(label));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
  const port = int.fromEnvironment('GDV_REPLAY_PORT', defaultValue: 8787);
  expect(find.textContaining('127.0.0.1:$port'), findsOneWidget);
  expect(tester.widget<TextField>(find.byType(TextField)).obscureText, isTrue);
  await tester.enterText(find.byType(TextField), 'a' * 32);
  await tester.pump();
  await tester.tap(find.text('Load replay'));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

void main() {
  testWidgets(
    'cancelling does not send anything and 429 prevents immediate retries',
    (tester) async {
      var calls = 0;
      await tester.pumpWidget(
        MainApp(
          sample: true,
          loadReplay: (token) async {
            calls++;
            expect(token, 'a' * 32);
            throw const ServiceRefused(429, retrySeconds: 30);
          },
        ),
      );
      await tester.tap(find.text('Play local replay'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.text('Cancel'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(calls, 0);
      await playLocal(tester);
      expect(find.textContaining('Rate limited'), findsOneWidget);
      expect(find.byType(TextField), findsNothing);
      await tester.pump(const Duration(seconds: 31));
      expect(calls, 1);
      expect(find.text('Play local replay'), findsOneWidget);
    },
  );

  testWidgets('the default app has no service control', (tester) async {
    await tester.pumpWidget(const MainApp(sample: true));
    expect(find.text('Play local replay'), findsNothing);
    expect(find.byTooltip('Play sample flight'), findsOneWidget);
  });

  testWidgets('only a tap fetches the clearly labelled local simulation', (
    tester,
  ) async {
    var requests = 0;
    await tester.pumpWidget(
      MainApp(
        sample: true,
        loadReplay: (token) async {
          requests++;
          return ReplaySnapshot.parse(replayFixture());
        },
      ),
    );
    expect(requests, 0);
    await playLocal(tester);
    await tester.pump();
    expect(requests, 1);
    await tester.tap(find.text('Simulated replay · GDV 02'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Simulated · Local replay'), findsOneWidget);
    expect(find.textContaining('Revision 1'), findsOneWidget);
    expect(find.textContaining('Offline replay'), findsNothing);
  });

  testWidgets(
    'a failed local service leaves USGS and offline playback usable',
    (tester) async {
      var requests = 0;
      await tester.pumpWidget(
        MainApp(
          load: () async {
            requests++;
            return fixture(generated: DateTime.now());
          },
          loadReplay: (token) async => throw const FormatException(),
        ),
      );
      await tester.pump();
      await playLocal(tester);
      await tester.pump();
      expect(find.textContaining('Local replay unavailable'), findsOneWidget);
      await tester.tap(find.byTooltip('Refresh earthquakes'));
      await tester.pump();
      expect(requests, 2);
      expect(find.textContaining('1 event'), findsOneWidget);
      await tester.tap(find.byTooltip('Play sample flight'));
      await tester.pump();
      expect(find.text('Simulated flight · GDV 01'), findsOneWidget);
    },
  );

  testWidgets('a late response cannot replace the offline flight', (
    tester,
  ) async {
    final pending = Completer<ReplaySnapshot>();
    await tester.pumpWidget(
      MainApp(sample: true, loadReplay: (token) => pending.future),
    );
    await playLocal(tester);
    await tester.pump();
    await tester.tap(find.byTooltip('Play sample flight'));
    await tester.pump();
    pending.complete(ReplaySnapshot.parse(replayFixture()));
    await tester.pump();
    expect(find.text('Simulated flight · GDV 01'), findsOneWidget);
  });
}
