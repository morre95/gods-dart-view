import 'package:material_ui/material_ui.dart';

import '../layers/flights.dart';
import 'events.dart';
import 'flight_card.dart';
import 'search_list.dart';

class FlightList extends StatelessWidget {
  const FlightList(this.aircraft, this.status, {super.key});
  final List<Aircraft> aircraft;
  final String status;

  @override
  Widget build(BuildContext context) => SearchList(
    status: status,
    hint: 'Search by callsign or category',
    empty: 'No matching aircraft',
    items: [
      for (final e in aircraft)
        (
          id: e.id,
          title: flightName(e),
          subtitle: '${e.category} · ${flightAltitude(e)}',
          search: '${flightName(e)} ${e.category}',
          leading: const Icon(Icons.flight, color: mint),
        ),
    ]..sort((a, b) => a.title.compareTo(b.title)),
  );
}
