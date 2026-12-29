import 'dart:async';

import 'package:flutter/foundation.dart';

import '../layers/quakes.dart';

/// Only [refresh] can publish a network result. Each pause invalidates in-flight replies.
class Feed extends ChangeNotifier {
  Feed({
    this.sample = false,
    this.load = fetchDay,
    this.now = DateTime.now,
    this.onAccepted,
  });
  final Future<String> Function() load;
  final DateTime Function() now;
  final void Function(String, DateTime)? onAccepted;
  bool sample;
  bool visible = true;
  bool loading = false;
  bool _foreground = true;
  bool _cached = false;
  int _generation = 0;
  int _failures = 0;
  Timer? _timer;
  Day? _day;
  Day? get day => sample || expired ? null : _day;
  bool get _enabled => visible && _foreground && !sample;
  Duration get _age => now().difference(_day!.generated);
  bool get expired => _day != null && _age >= const Duration(hours: 24);
  bool get stale =>
      !sample &&
      (_cached ||
          _failures > 0 ||
          (_day != null && _age >= const Duration(minutes: 5)));
  List<Quake> get events => sample ? samples : day?.events ?? const [];
  Duration get nextDelay => Duration(
    minutes: _failures <= 1
        ? 1
        : _failures == 2
        ? 2
        : 5,
  );
  String get status {
    if (sample) return 'Sample · Simulated';
    if (expired) return 'USGS · Expired';
    if (_day == null) {
      return loading ? 'USGS · Connecting…' : 'USGS · Unavailable';
    }
    final age = _age.inHours > 0
        ? '${_age.inHours} h ago'
        : _age.inMinutes > 0
        ? '${_age.inMinutes} min ago'
        : 'just now';
    final count = events.length;
    return 'USGS · ${stale ? "Stale · " : ""}$age\n$count ${count == 1 ? "event" : "events"} · Past day';
  }

  void restore(Day data) {
    if (data.fetched.isAfter(now().add(const Duration(minutes: 5)))) return;
    if (_day == null &&
        now().difference(data.generated) < const Duration(hours: 24)) {
      _day = data;
      _cached = true;
    }
  }

  Future<void> refresh() async {
    if (!_enabled || loading) return;
    _timer?.cancel();
    final ticket = ++_generation;
    loading = true;
    notifyListeners();
    try {
      final raw = await load();
      if (ticket != _generation) return;
      final data = parseDay(raw, now());
      if (_day != null && data.generated.isBefore(_day!.generated)) {
        throw const FormatException('Older generation');
      }
      _day = data;
      _cached = false;
      _failures = 0;
      if (!expired) onAccepted?.call(raw, data.fetched);
    } on Exception {
      if (ticket == _generation) _failures++;
    } finally {
      if (ticket == _generation) {
        loading = false;
        _timer = Timer(nextDelay, refresh);
        notifyListeners();
      }
    }
  }

  void setVisible(bool value) {
    if (visible == value) return;
    visible = value;
    _reschedule();
  }

  void setSample(bool value) {
    if (sample == value) return;
    sample = value;
    _reschedule();
  }

  void setForeground(bool value) {
    if (_foreground == value) return;
    _foreground = value;
    _reschedule();
  }

  void _reschedule() {
    _cancel();
    if (_enabled) {
      refresh();
    } else {
      notifyListeners();
    }
  }

  void _cancel() {
    _generation++;
    loading = false;
    _timer?.cancel();
  }

  @override
  void dispose() {
    _cancel();
    super.dispose();
  }
}
