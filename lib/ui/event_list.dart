import 'package:material_ui/material_ui.dart';

import '../layers/quakes.dart';
import 'events.dart';
import 'search_list.dart';

class EventList extends StatelessWidget {
  const EventList(this.events, this.status, {super.key});
  final List<Quake> events;
  final String status;

  @override
  Widget build(BuildContext context) => SearchList(
    status: status,
    hint: 'Search by place or event ID',
    empty: 'No matching earthquakes',
    items: [
      for (final e in events)
        (
          id: e.point.id,
          title: e.place,
          subtitle: e.occurred == null ? 'Sample' : utc(e.occurred),
          search: '${e.place} ${e.point.id}',
          leading: Magnitude(e),
        ),
    ],
  );
}
