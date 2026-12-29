import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:gods_dart_view/data/refresh.dart';

import 'feed_fixture.dart';

void main() {
  test(
    'obsolete requests and older snapshots cannot replace a revision',
    () async {
      final requests = <Completer<String>>[];
      final feed = Feed(
        now: () => epoch,
        load: () {
          final request = Completer<String>();
          requests.add(request);
          return request.future;
        },
      );
      addTearDown(feed.dispose);
      final first = feed.refresh();
      feed.setForeground(false);
      feed.setForeground(true);
      feed.setForeground(true);
      expect(requests, hasLength(2));
      requests.last.complete(fixture(mag: 4));
      await Future<void>.delayed(Duration.zero);
      requests.first.complete(fixture(mag: 1));
      await first;
      expect(feed.events.single.point.magnitude, 4);
      final third = feed.refresh();
      requests.last.complete(
        fixture(generated: epoch.subtract(const Duration(minutes: 1))),
      );
      await third;
      expect(feed.events.single.point.magnitude, 4);
      expect(feed.status, contains('Stale'));
    },
  );
  test(
    'errors keep a labelled last good snapshot until valid recovery or expiry',
    () async {
      var time = epoch;
      var json = fixture();
      final feed = Feed(now: () => time, load: () async => json);
      addTearDown(feed.dispose);
      await feed.refresh();
      expect(feed.status, contains('USGS'));
      json = 'broken';
      await feed.refresh();
      expect(feed.events, hasLength(1));
      expect(feed.status, contains('Stale'));
      expect(feed.nextDelay, const Duration(minutes: 1));
      await feed.refresh();
      expect(feed.nextDelay, const Duration(minutes: 2));
      time = epoch.add(const Duration(hours: 24));
      expect(feed.events, isEmpty);
      expect(feed.status, contains('Expired'));
      json = fixture(generated: time, count: 0);
      await feed.refresh();
      expect(feed.status, contains('0 events'));
      expect(feed.status, isNot(contains('Stale')));
    },
  );
  testWidgets(
    'scheduled work stops while hidden, in the background or in sample mode',
    (tester) async {
      int calls = 0;
      final feed = Feed(
        now: () => epoch,
        load: () async {
          calls++;
          return fixture();
        },
      );
      await feed.refresh();
      await tester.pump(const Duration(minutes: 1));
      expect(calls, 2);
      feed.setVisible(false);
      await tester.pump(const Duration(minutes: 2));
      expect(calls, 2);
      feed.setSample(true);
      feed.setVisible(true);
      expect(feed.status, contains('Sample'));
      await tester.pump(const Duration(minutes: 2));
      expect(calls, 2);
      feed.setForeground(false);
      feed.setSample(false);
      await tester.pump(const Duration(minutes: 2));
      expect(calls, 2);
      feed.setForeground(true);
      await tester.pump();
      expect(calls, 3);
      feed.dispose();
    },
  );
}
