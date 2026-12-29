import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gods_dart_view/data/cache.dart';
import 'package:gods_dart_view/data/gateway.dart';
import 'package:gods_dart_view/globe/view.dart';
import 'package:gods_dart_view/layers/quakes.dart';
import 'package:gods_dart_view/main.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';

// Trust the temporary loopback certificate only during a shared replay request.
class _SharedRequest extends ReplayRequest {
  _SharedRequest(super.destination, super.code, this.trust);
  final SecurityContext trust;

  @override
  Future<ReplaySnapshot> run() {
    final client = HttpClient(context: trust);
    return HttpOverrides.runZoned(super.run, createHttpClient: (_) => client);
  }
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  const certificate = String.fromEnvironment('GDV_SHARED_CERT');
  const own = 'http://127.0.0.1:8787';
  const shared = 'https://127.0.0.1:8788';

  testWidgets('switch operators and users while USGS stays direct', (
    tester,
  ) async {
    final trust = SecurityContext()
      ..setTrustedCertificatesBytes(base64Decode(certificate));
    final cache = (await Cache.open())!;
    final calls = <String>[];
    var days = 0;
    final globe = find.byType(GlobeView);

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
      final state = await cache.readState();
      await tester.pumpWidget(
        MainApp(
          cache: cache,
          saved: state,
          sample: state?.sample ?? false,
          restored: await cache.readDay(DateTime.now()),
          load: () async {
            final raw = await fetchDay();
            days++;
            return raw;
          },
          replayRequest: (destination, code) {
            final origin = destination.origin.toString();
            calls.add(origin);
            if (destination.mode == ServiceMode.shared) {
              expectSync(origin, shared);
              return _SharedRequest(destination, code, trust);
            }
            expectSync(origin, own);
            return ReplayRequest(destination, code);
          },
        ),
      );
      await waitFor(
        () => tester.state<GlobeViewState>(globe).ready,
        'initial Earth',
      );
      expect(tester.widget<GlobeView>(globe).replay!.visible, isFalse);
      expect(find.text('Play service replay'), findsNothing);
    }

    Future<void> enter(int index, String value) async {
      final field = find.byType(TextField).at(index);
      await tester.ensureVisible(field);
      await tester.enterText(field, value);
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
    }

    await open();
    await waitFor(
      () => days > 0 && tester.widget<GlobeView>(globe).markers.isNotEmpty,
      'direct USGS events',
    );
    final track = tester.widget<GlobeView>(globe).replay!;
    Future<void> play(String address, String label) async {
      await waitFor(
        () => find.text('Enable service').evaluate().isNotEmpty,
        'compatible $label',
      );
      await tap(find.text('Enable service'));
      expect(track.visible, isFalse);
      await tap(find.text('Play service replay'));
      await waitFor(() => track.elapsed >= 1, 'plotted GDV 02 from $label');
      expect(track.snapshot?.rows, hasLength(9));
      await tap(find.text('Simulated replay · GDV 02'));
      expect(find.text('Simulated · $label'), findsOneWidget);
      expect(find.text(address), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
    }

    await tap(find.byTooltip('Settings'));
    expect(find.text('Direct · USGS'), findsOneWidget);
    await tap(find.text('Self-hosted'));
    await enter(0, own);
    await enter(1, 'a' * 32);
    expect(calls, isEmpty);
    await tap(find.text('Test connection'));
    await play(own, 'Self-hosted service');
    final fixes = track.snapshot!.rows;
    await tap(find.byTooltip('Settings'));
    await tap(find.text('Change service'));
    await tap(find.text('Shared service'));
    await enter(0, shared);
    await enter(1, 'b' * 32);
    expect(find.text('Send to $shared'), findsOneWidget);
    expect(calls, [own, own]);
    await tap(find.text('Test connection'));
    expect(calls, [own, own, shared]);
    await play(shared, 'Shared service');
    expect(track.snapshot!.rows, fixes);
    await tap(find.byTooltip('Hide flight'));
    await tap(find.text('Play service replay'));
    await waitFor(
      () => find.textContaining('Rate limited').evaluate().isNotEmpty,
      'primary quota',
    );
    final before = days;
    await tap(find.byTooltip('Refresh earthquakes'));
    await waitFor(() => days > before, 'USGS during quota');
    expect(find.textContaining('Past day'), findsOneWidget);
    expect(find.textContaining('Stale'), findsNothing);
    expect(calls, [own, own, shared, shared, shared]);
    await tap(find.byTooltip('Settings'));
    expect(find.text('Shared service connected'), findsOneWidget);
    await tap(find.text('Change service'));
    await enter(1, 'c' * 32);
    await tap(find.text('Test connection'));
    await play(shared, 'Shared service');
    expect(track.snapshot!.rows, fixes);
    await tap(find.byTooltip('Settings'));
    await tap(find.text('Disconnect'));
    expect(track.snapshot, isNull);
    expect(track.visible, isFalse);
    await tester.pumpWidget(const SizedBox.shrink());
    await open();
    await tap(find.byTooltip('Settings'));
    expect(find.text('Disconnect'), findsNothing);
    expect(find.textContaining(shared), findsNothing);
    expect(find.text('Direct · USGS'), findsOneWidget);
    expect(calls, [own, own, shared, shared, shared, shared, shared]);
  }, skip: certificate.isEmpty);
}
