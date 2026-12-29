import 'package:flutter_test/flutter_test.dart';
import 'package:gods_dart_view/globe/layers.dart';
import 'package:gods_dart_view/globe/view.dart';
import 'package:gods_dart_view/main.dart';
import 'package:integration_test/integration_test.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('load Helsinki locally, release it and replay on the base map', (
    tester,
  ) async {
    await tester.pumpWidget(const MainApp(sample: true));
    final globe = find.byType(GlobeView);
    final state = tester.state<GlobeViewState>(globe);
    final view = tester.widget<GlobeView>(globe);
    final layers = view.layers!;
    final track = view.replay!;
    Future<void> waitFor(bool Function() check, String reason) async {
      final deadline = DateTime.now().add(const Duration(seconds: 30));
      while (!check() && DateTime.now().isBefore(deadline)) {
        await tester.pump(const Duration(milliseconds: 150));
      }
      expect(check(), isTrue, reason: reason);
    }

    await waitFor(() => state.ready, 'initial Earth');
    expect(MapLayer.values.any(layers.enabled), isFalse);
    layers.set(MapLayer.city, true);
    await waitFor(
      () => layers.status(MapLayer.city) != LayerStatus.loading,
      'Helsinki tiles',
    );
    expect(layers.status(MapLayer.city), LayerStatus.active);
    layers.set(MapLayer.city, false);
    await tester.pump(const Duration(milliseconds: 500));
    expect(MapLayer.values.any(layers.enabled), isFalse);
    await tester.tap(find.byTooltip('Play sample flight'));
    await waitFor(() => track.elapsed >= 1, 'first flight updates');
    expect(track.lon, greaterThan(165));
    expect(track.following, isTrue);
    await tester.tap(find.byTooltip('Release camera'));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.byTooltip('Pause flight'));
    await tester.pump(const Duration(seconds: 1));
    expect(track.following, isFalse);
    expect(track.playing, isFalse);
    final time = track.elapsed;
    await tester.pump(const Duration(seconds: 1));
    expect(track.elapsed, time);
    await tester.tap(find.byTooltip('Hide flight'));
    await tester.pump(const Duration(milliseconds: 500));
    expect(track.visible, isFalse);
    await tester.tap(find.byTooltip('Play sample flight'));
    await waitFor(
      () => track.elapsed >= 1 && track.following,
      'restarted flight',
    );
    expect(state.ready, isTrue);
  });
}
