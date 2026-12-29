import 'package:flutter_test/flutter_test.dart';
import 'package:gods_dart_view/main.dart';
import 'package:gods_dart_view/globe/view.dart';

void main() {
  testWidgets('a sample row and a marker open the same labelled record once', (
    tester,
  ) async {
    await tester.pumpWidget(const MainApp(sample: true));
    await tester.tap(find.byTooltip('Browse earthquakes'));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.text('Baja California'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('sample-1'), findsOneWidget);
    expect(find.textContaining('Sample'), findsWidgets);
    await tester.tap(find.byTooltip('Close details'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    final globe = tester.widget<GlobeView>(find.byType(GlobeView));
    globe.onPick('sample-1');
    globe.onPick('sample-1');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('sample-1'), findsOneWidget);
  });
}
