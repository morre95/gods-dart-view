import 'package:flutter_test/flutter_test.dart';
import 'package:gods_dart_view/main.dart';
import 'package:gods_dart_view/tracks/replay.dart';
import 'package:material_ui/material_ui.dart';

void main() {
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
