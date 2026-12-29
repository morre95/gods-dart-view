import 'package:flutter/foundation.dart';

import '../layers/flights.dart';
import 'gateway.dart';
import 'poll.dart';

/// Shows the connected service's latest aircraft report. Off by default,
/// because each refresh spends the operator's quota.
class LiveFlights extends ChangeNotifier {
  LiveFlights({required this.load, this.now = DateTime.now});

  static const interval = Duration(seconds: 15);
  static const longestWait = Duration(minutes: 1);
  static const lifetime = Duration(minutes: 10);
  static const _batch = 128;

  /// Null means the service was disconnected or replaced during the request.
  final Future<FlightReport?> Function() load;
  final DateTime Function() now;

  late final _poll = Poll<FlightReport?>(
    load: load,
    accept: _accept,
    fail: _fail,
    delay: () => _next,
    changed: notifyListeners,
  );

  bool _connected = false;
  bool _visible = false;
  bool _foreground = true;
  FlightReport? _report;
  String? _problem;
  Duration? _next;
  String? _selected;
  String? _following;
  ValueChanged<Map<String, Object>>? _send;
  int _revision = 0;

  bool get visible => _visible;
  bool get loading => _poll.loading;
  String? get following => _following;
  bool get _expired =>
      _report != null && now().difference(_report!.generated) >= lifetime;
  FlightReport? get report => _expired ? null : _report;
  List<Aircraft> get aircraft => report?.aircraft ?? const [];
  Aircraft? find(String? id) => aircraft.where((e) => e.id == id).firstOrNull;

  bool get stale {
    final current = _report;
    return _problem != null ||
        (current != null &&
            (current.delayed ||
                now().difference(current.generated) >=
                    const Duration(minutes: 1)));
  }

  String get status {
    final current = report;
    if (current == null) {
      return _expired
          ? 'adsb.lol · Expired'
          : _problem ?? 'adsb.lol · Connecting…';
    }
    final label = stale ? 'Stale · ' : '';
    return 'adsb.lol · $label${ago(current.generated, now())}\n'
        '${current.aircraft.length} aircraft · Observed';
  }

  void _accept(FlightReport? next) {
    if (next == null) return;
    final previous = _report;
    if (previous != null && next.generated.isBefore(previous.generated)) {
      throw const FormatException('Older report');
    }
    _report = next;
    _problem = null;
    _next = interval;
    _push();
  }

  void _fail(Exception error) {
    final (problem, wait) = switch (error) {
      ServiceRefused(status: 401) => ('Session expired or invalid', null),
      ServiceRefused(status: 403) => (
        'This session cannot view live aircraft',
        null,
      ),
      ServiceRefused(status: 503, retrySeconds: null) => (
        'Live aircraft are off on this service',
        null,
      ),
      ServiceRefused(status: 503) => ('Waiting for adsb.lol', longestWait),
      ServiceRefused(:final retrySeconds?) => (
        'Rate limited · Please wait',
        Duration(seconds: retrySeconds),
      ),
      _ => ('Service unavailable', const Duration(seconds: 30)),
    };
    _problem = problem;
    _next = wait;
    // Without permission to ask again there is nothing left to keep current.
    if (wait == null) _report = null;
    _push();
  }

  Future<void> refresh() async {
    if (_connected && _visible && _foreground) await _poll.run();
  }

  /// A new connection starts empty, including one that replaces another.
  void setConnected(bool value) {
    _connected = value;
    if (!value) _visible = false;
    _restart(clear: true);
  }

  void setVisible(bool value) {
    if (!_connected || _visible == value) return;
    _visible = value;
    _restart(clear: true);
  }

  void setForeground(bool value) {
    if (_foreground == value) return;
    _foreground = value;
    _restart(clear: false);
  }

  void _restart({required bool clear}) {
    _poll.stop();
    if (clear) {
      _report = null;
      _problem = null;
      _push();
    }
    notifyListeners();
    refresh();
  }

  void select(String? id) {
    _selected = id;
    _push();
  }

  void follow(String? id) {
    _following = id;
    _push();
    notifyListeners();
  }

  void connect(ValueChanged<Map<String, Object>>? send) {
    _send = send;
    if (aircraft.isNotEmpty) _push();
  }

  bool _current(Map<String, dynamic> message) =>
      message['revision'] == _revision;

  String? pick(Map<String, dynamic> message) {
    final id = message['id'];
    return _current(message) && id is String ? find(id)?.id : null;
  }

  /// The user moved the camera away from the followed aircraft.
  void released(Map<String, dynamic> message) {
    if (_current(message)) follow(null);
  }

  void _push() {
    if (find(_following) == null) _following = null;
    final time = now();
    final rows = [
      for (final e in aircraft)
        [
          e.id,
          e.lon,
          e.lat,
          e.altitude ?? 0,
          e.direction,
          e.stale(time),
          e.id == _selected || e.id == _following,
        ],
    ];
    _revision++;
    for (var start = 0; start == 0 || start < rows.length; start += _batch) {
      _send?.call({
        'first': start == 0,
        'last': start + _batch >= rows.length,
        'revision': _revision,
        'following': ?_following,
        'rows': rows.skip(start).take(_batch).toList(),
      });
    }
  }

  @override
  void dispose() {
    _poll.stop();
    super.dispose();
  }
}
