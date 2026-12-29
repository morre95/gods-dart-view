import 'package:flutter_test/flutter_test.dart';
import 'package:gods_dart_view/main.dart';
import 'package:gods_dart_view/globe/layers.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('map toggles are opt-in, survive a reload and ignore late status', () {
    final layers = MapLayers();
    addTearDown(layers.dispose);
    final calls = <Map<String, Object>>[];
    layers.connect(calls.add);
    expect(calls, isEmpty);
    layers.set(MapLayer.terrain, true);
    final first = calls.single;
    layers.set(MapLayer.terrain, false);
    layers.receive({...first, 'status': 'active'});
    expect(layers.status(MapLayer.terrain), LayerStatus.off);
    layers.set(MapLayer.satellite, true);
    layers.connect(calls.add);
    expect(calls.last['layer'], 'satellite');
    layers.receive({...calls.last, 'status': 'failed'});
    expect(layers.enabled(MapLayer.satellite), isFalse);
    expect(layers.status(MapLayer.satellite), LayerStatus.failed);
    layers.receive({...calls.last, 'status': 'active'});
    expect(layers.enabled(MapLayer.satellite), isFalse);
  });
  testWidgets('a layer can be enabled without altering the earthquake switch', (
    tester,
  ) async {
    await tester.pumpWidget(const MainApp(sample: true));
    await tester.tap(find.byTooltip('Map layers'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.text('Satellite imagery'));
    await tester.pump();
    expect(find.textContaining('Loading'), findsWidgets);
    expect(find.textContaining('NASA'), findsWidgets);
    expect(tester.widget<Switch>(find.byType(Switch).first).value, isTrue);
  });
}
