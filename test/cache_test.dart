import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gods_dart_view/data/cache.dart';

import 'feed_fixture.dart';

void main() {
  test(
    'a cold start restores only a valid recent snapshot and bounded view state',
    () async {
      final dir = await Directory.systemTemp.createTemp();
      addTearDown(() => dir.delete(recursive: true));
      final cache = Cache(dir);
      expect(await cache.readDay(epoch), isNull);
      await cache.saveDay(fixture(), epoch);
      expect((await cache.readDay(epoch))!.events.single.point.id, 'ak123');
      expect(await cache.readDay(epoch.add(const Duration(hours: 24))), isNull);
      await cache.saveState(
        visible: false,
        sample: false,
        selected: 'ak123',
        pose: [-117, 24, 1e6],
      );
      final saved = await cache.readState();
      expect(saved?.visible, isFalse);
      expect(saved?.selected, 'ak123');
      expect(saved?.pose, [-117, 24, 1e6]);
      await cache.saveState(
        visible: true,
        sample: true,
        selected: null,
        pose: [420, 24, 1],
      );
      expect((await cache.readState())?.pose, isNull);
      for (final file in dir.listSync().whereType<File>()) {
        await file.writeAsString('corrupted');
      }
      expect(await cache.readState(), isNull);
      expect(await cache.readDay(epoch), isNull);
    },
  );
}
