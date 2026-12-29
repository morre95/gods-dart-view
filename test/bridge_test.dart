import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:gods_dart_view/globe/bridge.dart';

void main() {
  test('only accepts current, known picks on the bound view', () {
    final bridge = GlobeBridge(2);
    final pick = {
      'v': 1,
      'session': 2,
      'revision': 4,
      'kind': 'pick',
      'id': 'sample:1',
    };
    String? read(Map<String, Object> m) =>
        bridge.pick(jsonEncode(m), 4, {'sample:1'});
    expect(read(pick), 'sample:1');
    for (final change in [
      {'session': 1},
      {'v': 2},
      {'kind': 'wrong'},
      {'revision': 3},
      {'id': 'unknown'},
      {'id': 1},
    ]) {
      expect(read({...pick, ...change}), isNull);
    }
    for (final invalid in ['{}', 'not json', 'false', ' ' * 2049]) {
      expect(bridge.pick(invalid, 4, {}), isNull);
    }
  });
  test('camera messages require finite coordinates and bounded height', () {
    final bridge = GlobeBridge(1);
    String message(List<num> pose) =>
        jsonEncode({'v': 1, 'session': 1, 'kind': 'camera', 'pose': pose});
    expect(bridge.camera(message([15, 40, 12000000])), [15, 40, 12000000]);
    expect(bridge.camera(message([15, 40, 12000000, 1, -1, 0])), [
      15,
      40,
      12000000,
      1,
      -1,
      0,
    ]);
    expect(bridge.camera(message([15, 40, 12000000, 1, 99, 0])), isNull);
    expect(bridge.camera(message([15, 92, 12000000])), isNull);
    expect(bridge.camera(message([0, 5, -100])), isNull);
  });
}
