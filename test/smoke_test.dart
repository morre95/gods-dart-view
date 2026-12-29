import 'package:flutter_test/flutter_test.dart';
import 'package:gods_dart_view/main.dart';

void main() {
  testWidgets('exposes an accessible globe and earthquake layer', (
    tester,
  ) async {
    await tester.pumpWidget(const MainApp(sample: true));
    expect(find.bySemanticsLabel('Earth globe'), findsOneWidget);
    expect(find.text('Earthquakes'), findsOneWidget);
  });
}
