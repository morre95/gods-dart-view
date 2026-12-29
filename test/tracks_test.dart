import 'package:flutter_test/flutter_test.dart';
import 'package:gods_dart_view/data/gateway.dart';
import 'package:gods_dart_view/main.dart';
import 'package:gods_dart_view/tracks/replay.dart';
import 'package:material_ui/material_ui.dart';

import 'replay_fixture.dart';

void main() {
  test('service fixes survive reconnect and replay but clear on hide', () {
    final replay = Replay();
    addTearDown(replay.dispose);
    final calls = <Map<String, Object>>[];
    final snapshot = ReplaySnapshot.parse(replayFixture());
    replay.connect(calls.add);
    replay.start(snapshot: snapshot);
    expect(calls.last['rows'], snapshot.rows);
    replay.togglePlay();
    expect(calls.last, isNot(contains('rows')));
    replay.connect(null);
    replay.connect(calls.add);
    expect(calls.last['action'], 'restore');
    expect(calls.last['rows'], snapshot.rows);
    replay.receive({
      'revision': calls.last['revision'],
      'elapsed': 40,
      'lon': -164,
      'lat': 49,
      'following': true,
    });
    replay.togglePlay();
    expect(calls.last['action'], 'start');
    expect(calls.last['rows'], snapshot.rows);
    replay.receive({
      'revision': calls.last['revision'],
      'elapsed': 1,
      'lon': 165,
      'lat': 46,
      'following': true,
    });
    replay.hide();
    expect(replay.snapshot, isNull);
    expect(replay.lon, isNull);
    expect(replay.lat, isNull);
    expect(replay.elapsed, 0);
    replay.start();
    expect(calls.last, isNot(contains('rows')));
  });

  test('late frames cannot resume a paused, ended or hidden sample', () {
    final replay = Replay();
    addTearDown(replay.dispose);
    final calls = <Map<String, Object>>[];
    replay.connect(calls.add);
    replay.start();
    final frame = {
      'revision': calls.last['revision'],
      'elapsed': 12.5,
      'lon': 176,
      'lat': 51,
      'following': true,
    };
    replay.receive(frame);
    expect(replay.elapsed, 12.5);
    replay.togglePlay();
    replay.receive({...frame, 'elapsed': 27});
    expect(replay.elapsed, 12.5);
    expect(replay.playing, isFalse);
    replay.togglePlay();
    replay.receive({
      ...frame,
      'revision': calls.last['revision'],
      'elapsed': 40,
    });
    expect(replay.playing, isFalse);
    expect(replay.finished, isTrue);
    replay.hide();
    replay.receive(frame);
    expect(replay.visible, isFalse);
    expect(calls.last['action'], 'hide');
  });
  testWidgets(
    'start, release, pause, hide and restart an explicitly simulated flight',
    (tester) async {
      await tester.pumpWidget(const MainApp(sample: true));
      Future<void> tap(String label) async {
        await tester.tap(find.byTooltip(label));
        await tester.pump();
      }

      await tap('Play sample flight');
      expect(find.textContaining('Simulated'), findsWidgets);
      await tap('Release camera');
      expect(find.byTooltip('Follow flight'), findsOneWidget);
      await tap('Pause flight');
      expect(find.byTooltip('Resume flight'), findsOneWidget);
      await tap('Hide flight');
      await tap('Play sample flight');
      expect(find.byTooltip('Pause flight'), findsOneWidget);
      expect(find.byType(Switch), findsOneWidget);
    },
  );
}
