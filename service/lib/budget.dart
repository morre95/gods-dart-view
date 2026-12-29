class QuotaExceeded implements Exception {
  const QuotaExceeded(this.retrySeconds);
  final int retrySeconds;
}

/// One window per local process. Keys come from approved sessions only.
class Budget {
  Budget({this.perUser = 12, this.shared = 40});

  final int perUser;
  final int shared;
  final _requests = <String, int>{};
  DateTime? _reset;
  int _reads = 0;

  void charge(String user, DateTime now, {required bool newRead}) {
    if (_reset == null || !now.isBefore(_reset!)) {
      _reset = now.add(const Duration(minutes: 1));
      _requests.clear();
      _reads = 0;
    }
    final used = _requests[user] ?? 0;
    if (used >= perUser || (newRead && _reads >= shared)) {
      final left = _reset!.difference(now).inMicroseconds;
      throw QuotaExceeded((left / Duration.microsecondsPerSecond).ceil());
    }
    _requests[user] = used + 1;
    if (newRead) _reads++;
  }
}
