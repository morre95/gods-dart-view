import 'package:flutter_test/flutter_test.dart';
import 'package:gods_dart_view/layers/quakes.dart';

import 'feed_fixture.dart';

void main() {
  test(
    'reads longitude first, preserves event ID, nullable magnitude and updates',
    () {
      final q = parseDay(fixture(mag: null), epoch).events.single;
      expect(q.point, (
        id: 'ak123',
        lon: -147.205,
        lat: 61.17,
        magnitude: null,
      ));
      expect(q.depthKm, 5);
      expect(q.occurred, epoch.subtract(const Duration(seconds: 2)));
      final revised = parseDay(fixture(mag: 1.75), epoch).events.single;
      expect(revised.point.id, q.point.id);
      expect(revised.point.magnitude, 1.75);
      expect(revised.magnitude, '1.75');
    },
  );
  test('malformed batches, duplicate ids and invalid coordinates or dates fail as a whole', () {
    for (final json in [
      '{}',
      'null',
      fixture(coords: [61, -147, 0]),
      fixture(coords: [181, 5, 4]),
      fixture(coords: [1, 2]),
      fixture(count: 2),
      fixture(time: 0),
      fixture(id: ''),
      fixture(generated: epoch.add(const Duration(hours: 1))),
      fixture().replaceFirst('"count":1', '"count":2'),
    ]) {
      expect(() => parseDay(json, epoch), throwsFormatException, reason: json);
    }
  });
  test('empty collections and excluded quarry blasts differ from errors', () {
    expect(parseDay(fixture(count: 0), epoch).events, isEmpty);
    expect(parseDay(fixture(type: 'quarry blast'), epoch).events, isEmpty);
  });
}
