import 'package:flutter_test/flutter_test.dart';
import 'package:gods_dart_view/data/gateway.dart';
import 'package:material_ui/material_ui.dart';

class FakeRequest<T> implements ServiceRequest<T> {
  FakeRequest(this.reply);
  final Future<T> Function() reply;
  bool cancelled = false;
  @override
  Future<T> run() => reply();
  @override
  void cancel() => cancelled = true;
}

Future<void> tap(WidgetTester tester, Finder target) async {
  await tester.ensureVisible(target);
  await tester.pump();
  await tester.tap(target);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
}

Future<void> enter(WidgetTester tester, int index, String value) async {
  final field = find.byType(TextField).at(index);
  await tester.ensureVisible(field);
  await tester.enterText(field, value);
  await tester.pump();
}
