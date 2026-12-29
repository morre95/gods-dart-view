import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';

import '../globe/bridge.dart';
import '../layers/quakes.dart';

typedef ViewState = ({
  bool visible,
  bool sample,
  String? selected,
  List<double>? pose,
});

/// The Android directory is app-private and excluded from device backups.
class Cache {
  Cache(this.dir);
  final Directory dir;
  Future<void> _tail = Future.value();

  static Future<Cache?> open() async {
    try {
      final path = await const MethodChannel('gdv/storage')
          .invokeMethod<String>('directory');
      return path == null ? null : Cache(Directory(path));
    } on Exception {
      return null;
    }
  }

  Future<void> _write(String name, String content) {
    return _tail = _tail.then((_) async {
      try {
        final file = File('${dir.path}/$name');
        final temp = File('${file.path}.tmp');
        await temp.writeAsString(content, flush: true);
        await temp.rename(file.path);
      } on IOException {
        // A storage failure should not disable live data.
      }
    });
  }

  Future<void> saveDay(String raw, DateTime fetched) =>
      _write('day', '${fetched.millisecondsSinceEpoch}\n$raw');

  Future<Day?> readDay(DateTime now) async {
    final file = File('${dir.path}/day');
    try {
      if (await file.length() > maxBytes + 32) return null;
      final data = await file.readAsString();
      final split = data.indexOf('\n');
      if (split <= 0) return null;
      final time = int.parse(data.substring(0, split));
      if (time <= 0 || time > now.millisecondsSinceEpoch + 300000) return null;
      final day = parseDay(
        data.substring(split + 1),
        DateTime.fromMillisecondsSinceEpoch(time, isUtc: true),
      );
      if (now.difference(day.generated) < const Duration(hours: 24)) return day;
      await file.delete();
    } on Exception {
      return null;
    }
    return null;
  }

  Future<void> saveState({
    required bool visible,
    required bool sample,
    required String? selected,
    required List<double>? pose,
  }) => _write(
    'view',
    jsonEncode({
      'visible': visible,
      'sample': sample,
      'selected': selected,
      'pose': pose,
    }),
  );

  Future<ViewState?> readState() async {
    try {
      final file = File('${dir.path}/view');
      if (await file.length() > 2048) return null;
      if (jsonDecode(await file.readAsString()) case {
        'visible': final bool visible,
        'sample': final bool sample,
        'selected': final String? id,
        'pose': final pose,
      }) {
        return (
          visible: visible,
          sample: sample,
          selected: id,
          pose: GlobeBridge.validPose(pose),
        );
      }
    } on Exception {
      return null;
    }
    return null;
  }
}
