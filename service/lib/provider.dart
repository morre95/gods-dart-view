import 'access.dart';
import 'budget.dart';

typedef Query = ({
  double west,
  double south,
  double east,
  double north,
  int limit,
});
typedef Fix = ({int time, num lon, num lat, num height});
typedef Load = Future<List<Fix>> Function(Query, Session);

// The only approved source is in memory. Requests cannot supply a destination.
Future<List<Fix>> loadFixture(Query query, Session session) async => [
  for (var i = 0; i < 9; i++)
    (
      time: DateTime.utc(2026, 1, 1, 0, i * 15).millisecondsSinceEpoch,
      lon: (344 + 4 * i) % 360 - 180,
      lat: const [46, 47, 48, 49, 50, 50.5, 50.2, 49.7, 49][i],
      height: 10800,
    ),
];

class ReplayProvider {
  ReplayProvider({
    this.load = loadFixture,
    this.timeout = const Duration(seconds: 2),
    Budget? budget,
  }) : _budget = budget ?? Budget();

  final Budget _budget;
  final Load load;
  final Duration timeout;
  final _pending = <(String, Query), Future<List<Fix>>>{};

  Future<List<Fix>> read(Query query, Session session, DateTime now) async {
    final scope = session.publicScope;
    final key = scope == null || scope.isEmpty ? null : (scope, query);
    final existing = key == null ? null : _pending[key];
    _budget.charge(session.user, now, newRead: existing == null);
    if (existing != null) return existing;

    final result = load(query, session).timeout(timeout);
    if (key != null) _pending[key] = result;
    try {
      return await result;
    } finally {
      if (key != null) _pending.remove(key);
    }
  }
}
