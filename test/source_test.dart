import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:gods_dart_view/main.dart';

import 'feed_fixture.dart';

void main() {
  testWidgets(
    'source and exact fetch time are accessible, list searches by id',
    (tester) async {
      await tester.pumpWidget(
        MainApp(load: () async => fixture(generated: DateTime.now())),
      );
      await tester.pump();
      expect(find.textContaining('USGS'), findsOneWidget);
      await tester.tap(find.byTooltip('Browse earthquakes'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.enterText(find.byType(TextField), 'nowhere');
      await tester.pump();
      expect(find.text('No matching earthquakes'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'ak123');
      await tester.pump();
      await tester.tap(find.text('Test site'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.textContaining('Fetched'), findsOneWidget);
      expect(find.text('ak123'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
  testWidgets('no data and sample remain distinct at large text sizes', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(340, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(MainApp(load: () async => 'broken'));
    await tester.pump();
    expect(find.textContaining('Unavailable'), findsOneWidget);
    await tester.tap(find.byTooltip('Sources and credits'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.ensureVisible(find.text('Use sample data'));
    await tester.tap(find.text('Use sample data'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.textContaining('Simulated'), findsWidgets);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
