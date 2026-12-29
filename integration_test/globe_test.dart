import 'dart:convert';
import 'dart:ui' show FrameTiming;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gods_dart_view/globe/view.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;
  testWidgets('render packaged Earth with one and 1000 synthetic points', (
    tester,
  ) async {
    final key = GlobalKey<GlobeViewState>();
    final watch = Stopwatch()..start();
    int? session;
    for (final count in [1, 1000]) {
      final rows = List<Marker>.generate(
        count,
        (i) => (
          id: 'sample-$i',
          lon: -117.0 + (i * 17 % 60) - 30,
          lat: 24.0 + (i * 13 % 55) - 27,
          magnitude: 3.0,
        ),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            // Keep Flutter producing frames while Cesium animates independently.
            body: Column(
              children: [
                const LinearProgressIndicator(),
                Expanded(
                  child: GlobeView(key: key, markers: rows, onPick: (_) {}),
                ),
              ],
            ),
          ),
        ),
      );
      final state = key.currentState!;
      for (var i = 0; i < 300 && !state.ready; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(state.ready, isTrue, reason: 'Local globe failed to signal ready');
      final readyMs = watch.elapsedMilliseconds;
      await tester.pump(const Duration(milliseconds: 400));
      final timings = <FrameTiming>[];
      void collect(List<FrameTiming> batch) => timings.addAll(batch);
      binding.addTimingsCallback(collect);
      final result = await state.measureRoute();
      await tester.pump(const Duration(milliseconds: 500));
      binding.removeTimingsCallback(collect);
      session ??= result['session'] as int;
      expect(result['session'], session);
      expect(timings.length, greaterThan(1));
      expect(result['points'], count);
      expect(result['frames'], greaterThan(1));
      double? p95(Duration Function(FrameTiming) time) {
        if (timings.isEmpty) return null;
        final sorted = timings.map((t) => time(t).inMicroseconds).toList()
          ..sort();
        return sorted[(sorted.length * 0.95).ceil() - 1] / 1000;
      }

      final report = {
        if (count == 1) 'firstReadyMs': readyMs,
        'flutterFrames': timings.length,
        'flutterBuildP95Ms': p95((t) => t.buildDuration),
        'flutterRasterP95Ms': p95((t) => t.rasterDuration),
        'globe': result,
      };
      (binding.reportData ??= {})['points$count'] = report;
      debugPrint('Globe timing ${jsonEncode(report)}');
    }

    // Exercise the same Flutter boundary as onRenderProcessGone without
    // terminating a shared WebView process on a developer's phone.
    await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
      'gdv/globe/$session',
      const StandardMethodCodec().encodeMethodCall(const MethodCall('failure')),
      null,
    );
    await tester.pump();
    expect(key.currentState!.ready, isFalse);
    for (var i = 0; i < 300 && !key.currentState!.ready; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(key.currentState!.ready, isTrue);
    expect(find.byType(GlobeView), findsOneWidget);
  });
}
