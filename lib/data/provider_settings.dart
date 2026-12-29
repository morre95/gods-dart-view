import '../layers/flights.dart';
import 'gateway.dart';

typedef RequestFactory<T> = ServiceRequest<T> Function(Destination, String);

class SessionConflict extends FormatException {
  const SessionConflict() : super('Use a new session for this destination');
}

class _Session {
  const _Session(this.destination, this.code);
  final Destination destination;
  final String code;
}

/// Keeps only the newest request. A cancelled or replaced one returns null.
class _Latest<T> {
  ServiceRequest<T>? _pending;

  Future<T?> run(ServiceRequest<T> call) async {
    cancel();
    _pending = call;
    try {
      final result = await call.run();
      return _pending == call ? result : null;
    } on Exception {
      if (_pending != call) return null;
      rethrow;
    } finally {
      if (_pending == call) _pending = null;
    }
  }

  void cancel() {
    final call = _pending;
    _pending = null;
    call?.cancel();
  }
}

/// Only a successful probe can create an enabled session. Neither the session
/// nor the response is written to the public feed cache.
class ProviderSettings {
  ProviderSettings({
    this._request = ReplayRequest.new,
    this._flights = FlightsRequest.new,
  });

  final RequestFactory<ReplaySnapshot> _request;
  final RequestFactory<FlightReport> _flights;
  final _replay = _Latest<ReplaySnapshot>();
  final _live = _Latest<FlightReport>();
  _Session? _active;
  _Session? _tested;

  Destination? get active => _active?.destination;

  Future<bool> testConnection(Destination destination, String code) async {
    discardTest();
    if (!validSessionCode(code)) throw const FormatException('Invalid session');
    if (_active?.code == code &&
        _active?.destination.origin != destination.origin) {
      throw const SessionConflict();
    }
    final session = _Session(destination, code);
    if (await _replay.run(_request(destination, code)) == null) return false;
    _tested = session;
    return true;
  }

  void enable() {
    final session = _tested;
    if (session == null) throw StateError('Test this connection first');
    _live.cancel();
    _active = session;
    _tested = null;
  }

  Future<ReplaySnapshot?> load() async {
    final session = _active;
    if (session == null) return null;
    discardTest();
    return _replay.run(_request(session.destination, session.code));
  }

  Future<FlightReport?> loadFlights() async {
    final session = _active;
    if (session == null) return null;
    return _live.run(_flights(session.destination, session.code));
  }

  void discardTest() {
    _tested = null;
    _replay.cancel();
  }

  void disconnect() {
    discardTest();
    _live.cancel();
    _active = null;
  }
}
