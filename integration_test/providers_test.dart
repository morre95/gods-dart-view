import 'package:flutter_test/flutter_test.dart';
import 'package:gods_dart_view/data/cache.dart';
import 'package:gods_dart_view/data/gateway.dart';
import 'package:gods_dart_view/globe/view.dart';
import 'package:gods_dart_view/main.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('connect GDV 02, disconnect and reopen without a service', (
    tester,
  ) async {
    final storage = await Cache.open();
    final dir = await storage!.dir.createTemp('provider-test-');
    addTearDown(() => dir.delete(recursive: true));
    final cache = Cache(dir);
    var requests = 0;
    final globe = find.byType(GlobeView);
    const address = 'http://127.0.0.1:8787';

    Future<void> waitFor(bool Function() check, String reason) async {
      final deadline = DateTime.now().add(const Duration(seconds: 30));
      while (!check() && DateTime.now().isBefore(deadline)) {
        await tester.pump(const Duration(milliseconds: 150));
      }
      expect(check(), isTrue, reason: reason);
    }

    Future<void> tap(Finder target) async {
      await tester.ensureVisible(target);
      await tester.pump(const Duration(milliseconds: 200));
      await tester.tap(target);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
    }

    Future<void> open() async {
      final saved = await cache.readState();
      await tester.pumpWidget(
        MainApp(
          cache: cache,
          sample: saved?.sample ?? true,
          saved: saved,
          restored: await cache.readDay(DateTime.now()),
          replayRequest: (destination, code) {
            requests++;
            return ReplayRequest(destination, code);
          },
        ),
      );
      await waitFor(
        () => tester.state<GlobeViewState>(globe).ready,
        'initial Earth',
      );
      expect(find.text('Play service replay'), findsNothing);
    }

    await open();
    final track = tester.widget<GlobeView>(globe).replay!;
    await tap(find.byTooltip('Settings'));
    await tap(find.text('Self-hosted'));
    final fields = find.byType(TextField);
    await tester.ensureVisible(fields.first);
    await tester.enterText(fields.first, address);
    await tester.pump();
    await tester.ensureVisible(fields.last);
    await tester.enterText(fields.last, 'a' * 32);
    await tester.pump();
    expect(find.textContaining(address), findsWidgets);
    expect(requests, 0);
    await tap(find.text('Test connection'));
    await waitFor(
      () => find.text('Enable service').evaluate().isNotEmpty,
      'compatible sample',
    );
    expect(requests, 1);
    expect(track.visible, isFalse);
    await tap(find.text('Enable service'));
    await tap(find.text('Play service replay'));
    await waitFor(() => track.elapsed >= 1, 'plotted GDV 02');
    expect(track.snapshot?.rows, hasLength(9));
    expect(track.lat, closeTo(46 + track.elapsed / 5, 0.01));
    await tap(find.text('Simulated replay · GDV 02'));
    expect(find.text('Simulated · Self-hosted service'), findsOneWidget);
    expect(find.text(address), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tap(find.byTooltip('Settings'));
    await tap(find.text('Disconnect'));
    expect(track.snapshot, isNull);
    expect(track.visible, isFalse);
    expect(find.text('Play service replay'), findsNothing);
    expect(requests, 2);
    await tester.pumpWidget(const SizedBox.shrink());
    await open();
    await tap(find.byTooltip('Settings'));
    expect(find.textContaining(address), findsNothing);
    expect(find.text('Disconnect'), findsNothing);
    await tester.binding.handlePopRoute();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tap(find.byTooltip('Play sample flight'));
    await waitFor(
      () => tester.widget<GlobeView>(globe).replay!.elapsed >= 1,
      'bundled GDV 01',
    );
    expect(find.text('Simulated flight · GDV 01'), findsOneWidget);
    expect(requests, 2);
  }, skip: !const bool.fromEnvironment('GDV_PROVIDER_CHECK'));
}
