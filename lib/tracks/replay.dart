import 'package:flutter/foundation.dart';

import '../data/gateway.dart';

/// The renderer interpolates between samples. Flutter receives coarse progress
/// updates and owns transport controls across platform view recreation.
class Replay extends ChangeNotifier {
  static const duration = 40;
  bool visible = false;
  bool playing = false;
  bool following = false;
  double elapsed = 0;
  double? lon;
  double? lat;
  ReplaySnapshot? _snapshot;
  ReplaySnapshot? get snapshot => _snapshot;
  int _revision = 0;
  ValueChanged<Map<String, Object>>? _send;
  bool get finished => elapsed >= duration;

  void connect(ValueChanged<Map<String, Object>>? send) {
    _send = send;
    if (visible && send != null) _command('restore');
  }

  void _command(String action) {
    _send?.call({
      'revision': ++_revision,
      'action': action,
      'elapsed': elapsed,
      'playing': playing,
      'following': following,
      if (action == 'start' || action == 'restore') 'rows': ?_snapshot?.rows,
    });
    notifyListeners();
  }

  void start({bool follow = true, ReplaySnapshot? snapshot}) {
    _snapshot = snapshot;
    elapsed = 0;
    lon = null;
    lat = null;
    visible = true;
    playing = true;
    following = follow;
    _command('start');
  }

  void togglePlay() {
    if (finished) return start(follow: following, snapshot: _snapshot);
    playing = !playing;
    _command('play');
  }

  void follow(bool value) {
    if (!visible || following == value) return;
    following = value;
    _command('follow');
  }

  void hide() {
    _snapshot = null;
    lon = lat = null;
    elapsed = 0;
    playing = following = visible = false;
    _command('hide');
  }

  bool accepts(Map<String, dynamic> message) =>
      visible && message['revision'] == _revision;

  void receive(Map<String, dynamic> message) {
    if (!accepts(message)) return;
    if (message
        case {
          'elapsed': final num time,
          'lon': final num x,
          'lat': final num y,
          'following': final bool follows,
        }
        when time >= elapsed &&
            time <= duration &&
            x.abs() <= 180 &&
            y.abs() <= 90) {
      elapsed = time.toDouble();
      lon = x.toDouble();
      lat = y.toDouble();
      following = follows;
      if (finished) playing = false;
      notifyListeners();
    }
  }
}
