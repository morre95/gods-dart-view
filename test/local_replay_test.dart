import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:gods_dart_view/data/gateway.dart';
import 'package:gods_dart_view/main.dart';

import 'feed_fixture.dart';
import 'replay_fixture.dart';

void main() {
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
        loadReplay: () async {
          requests++;
          return ReplaySnapshot.parse(replayFixture());
        },
      ),
    );
    expect(requests, 0);
    await tester.tap(find.text('Play local replay'));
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
          loadReplay: () async => throw const FormatException(),
        ),
      );
      await tester.pump();
      await tester.tap(find.text('Play local replay'));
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
      MainApp(sample: true, loadReplay: () => pending.future),
    );
    await tester.tap(find.text('Play local replay'));
    await tester.pump();
    await tester.tap(find.byTooltip('Play sample flight'));
    await tester.pump();
    pending.complete(ReplaySnapshot.parse(replayFixture()));
    await tester.pump();
    expect(find.text('Simulated flight · GDV 01'), findsOneWidget);
  });
}
