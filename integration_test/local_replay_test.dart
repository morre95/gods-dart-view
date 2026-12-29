import 'package:flutter_test/flutter_test.dart';
import 'package:gods_dart_view/globe/view.dart';
import 'package:gods_dart_view/main.dart';
import 'package:integration_test/integration_test.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
    'load a local simulation, verify the plotted flight, then play offline',
    (tester) async {
      await tester.pumpWidget(const MainApp(sample: true));
      final globe = find.byType(GlobeView);
      final state = tester.state<GlobeViewState>(globe);
      final track = tester.widget<GlobeView>(globe).replay!;

      Future<void> waitFor(bool Function() check, String reason) async {
        final deadline = DateTime.now().add(const Duration(seconds: 30));
        while (!check() && DateTime.now().isBefore(deadline)) {
          await tester.pump(const Duration(milliseconds: 150));
        }
        expect(check(), isTrue, reason: reason);
      }

      await waitFor(() => state.ready, 'initial Earth');
      await tester.tap(find.text('Play local replay'));
      await waitFor(() => track.elapsed >= 1, 'local fixture with adb reverse');
      expect(track.snapshot?.rows, hasLength(9));
      // The local path starts at 46 degrees. The bundled path starts at 48.5.
      expect(track.lat, closeTo(46 + track.elapsed / 5, 0.01));
      await tester.tap(find.text('Simulated replay · GDV 02'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Simulated · Local replay'), findsOneWidget);
      expect(find.textContaining('Local fixture · Revision 1'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await waitFor(() => track.lon != null && track.lon! < 0, 'date line');
      await tester.tap(find.byTooltip('Hide flight'));
      await tester.pump();
      expect(track.snapshot, isNull);
      await tester.tap(find.byTooltip('Play sample flight'));
      await waitFor(() => track.elapsed >= 1, 'offline playback');
      expect(find.text('Simulated flight · GDV 01'), findsOneWidget);
      expect(track.lat, closeTo(48.5 + track.elapsed / 5, 0.01));
    },
    skip: !const bool.fromEnvironment('GDV_LOCAL_REPLAY'),
  );
}
