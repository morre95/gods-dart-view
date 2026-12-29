import 'gateway.dart';

typedef RequestFactory = ReplayRequest Function(Destination, String);

class SessionConflict extends FormatException {
  const SessionConflict() : super('Use a new session for this destination');
}

class _Session {
  const _Session(this.destination, this.code);
  final Destination destination;
  final String code;
}

/// Only a successful probe can create an enabled session. Neither the session
/// nor the response is written to the public feed cache.
class ProviderSettings {
  ProviderSettings({this._request = ReplayRequest.new});

  final RequestFactory _request;
  _Session? _active;
  _Session? _tested;
  ReplayRequest? _pending;

  Destination? get active => _active?.destination;

  Future<bool> testConnection(Destination destination, String code) async {
    discardTest();
    if (!validSessionCode(code)) throw const FormatException('Invalid session');
    if (_active?.code == code &&
        _active?.destination.origin != destination.origin) {
      throw const SessionConflict();
    }
    final session = _Session(destination, code);
    return await _fetch(session, testing: true) != null;
  }

  void enable() {
    final session = _tested;
    if (session == null) throw StateError('Test this connection first');
    _active = session;
    _tested = null;
  }

  Future<ReplaySnapshot?> load() async {
    final session = _active;
    if (session == null) return null;
    discardTest();
    return _fetch(session, testing: false);
  }

  Future<ReplaySnapshot?> _fetch(
    _Session session, {
    required bool testing,
  }) async {
    final call = _pending = _request(session.destination, session.code);
    try {
      final result = await call.run();
      if (_pending != call) return null;
      if (testing) _tested = session;
      return result;
    } on Exception {
      if (_pending != call) return null;
      rethrow;
    } finally {
      if (_pending == call) _pending = null;
    }
  }

  void discardTest() {
    _tested = null;
    final call = _pending;
    _pending = null;
    call?.cancel();
  }

  void disconnect() {
    discardTest();
    _active = null;
  }
}
