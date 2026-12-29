import 'dart:convert';

/// One channel per native view. Recreated views cannot select old records.
class GlobeBridge {
  const GlobeBridge(this.session);
  final int session;

  Map<String, dynamic>? decode(String raw) {
    if (raw.length > 2048) return null;
    try {
      final value = jsonDecode(raw);
      if (value is Map<String, dynamic> &&
          value['v'] == 1 &&
          value['session'] == session) {
        return value;
      }
    } on FormatException {
      return null;
    }
    return null;
  }

  String? pick(String raw, int revision, Set<String> ids) {
    final message = decode(raw);
    final id = message?['id'];
    if (message?['kind'] != 'pick' ||
        message?['revision'] != revision ||
        id is! String ||
        !ids.contains(id)) {
      return null;
    }
    return id;
  }

  List<double>? camera(String raw) {
    final message = decode(raw);
    return message?['kind'] == 'camera' ? validPose(message?['pose']) : null;
  }

  static List<double>? validPose(Object? pose) {
    if (pose is! List ||
        (pose.length != 3 && pose.length != 6) ||
        !pose.every((e) => e is num && e.isFinite)) {
      return null;
    }
    final p = pose.cast<num>().map((e) => e.toDouble()).toList();
    if (p[0].abs() > 180 || p[1].abs() > 90 || p[2] <= 0 || p[2] > 60000000) {
      return null;
    }
    if (p.length == 6 &&
        (p[3].abs() > 6.284 || p[4].abs() > 1.571 || p[5].abs() > 6.284)) {
      return null;
    }
    return p;
  }
}
