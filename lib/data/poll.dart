import 'dart:async';

/// Runs one load at a time. Stopping discards the reply still in flight.
class Poll<T> {
  Poll({
    required this.load,
    required this.accept,
    required this.fail,
    required this.delay,
    required this.changed,
  });

  final Future<T> Function() load;

  /// May throw to reject an invalid reply, which then counts as a failure.
  final void Function(T) accept;
  final void Function(Exception) fail;

  /// Time until the next load. Null ends the polling.
  final Duration? Function() delay;
  final void Function() changed;

  bool _loading = false;
  int _generation = 0;
  Timer? _timer;
  bool get loading => _loading;

  Future<void> run() async {
    if (_loading) return;
    _timer?.cancel();
    final ticket = ++_generation;
    _loading = true;
    changed();
    try {
      final value = await load();
      if (ticket != _generation) return;
      accept(value);
    } on Exception catch (error) {
      if (ticket == _generation) fail(error);
    } finally {
      if (ticket == _generation) {
        _loading = false;
        final wait = delay();
        if (wait != null) _timer = Timer(wait, run);
        changed();
      }
    }
  }

  void stop() {
    _generation++;
    _loading = false;
    _timer?.cancel();
  }
}
