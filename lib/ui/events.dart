import 'package:material_ui/material_ui.dart';

import '../layers/quakes.dart';

const mint = Color(0xFF72E0CE);
const amber = Color(0xFFFFBC64);
const secondary = Color(0xFFADBFD2);
const panel = Color(0xFF112132);
String utc(DateTime? t) => t == null
    ? 'Unknown'
    : '${t.toUtc().toIso8601String().substring(0, 19).replaceAll('T', ' ')} UTC';

class Magnitude extends StatelessWidget {
  const Magnitude(this.event, {super.key});
  final Quake event;
  @override
  Widget build(BuildContext context) {
    final color = (event.point.magnitude ?? 0) >= 4.5
        ? const Color(0xFFFF907B)
        : amber;
    return Semantics(
      label: 'Magnitude ${event.point.magnitude ?? "unknown"}',
      excludeSemantics: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          color: color.withValues(alpha: 0.12),
        ),
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Text(
            'M ${event.magnitude}',
            style: TextStyle(color: color, fontWeight: FontWeight.w700),
          ),
        ),
      ),
    );
  }
}

class EventDetails extends StatelessWidget {
  const EventDetails(this.event, this.status, {this.fetched, super.key});
  final DateTime? fetched;
  final Quake event;
  final String status;

  @override
  Widget build(BuildContext context) {
    final e = event;
    final p = e.point;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(22, 0, 22, 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Magnitude(e),
              const SizedBox(width: 12),
              Expanded(
                child: Text(status, style: const TextStyle(color: mint)),
              ),
              IconButton(
                tooltip: 'Close details',
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(e.place, style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 8),
          Text(
            e.occurred == null
                ? 'Sample event · Fictional data'
                : utc(e.occurred),
            style: const TextStyle(color: secondary),
          ),
          const Divider(height: 30),
          Text('Depth  ${e.depthKm} km'),
          Text('Latitude  ${p.lat}°   Longitude  ${p.lon}°'),
          if (fetched != null)
            Text(
              'Fetched  ${utc(fetched)}',
              style: const TextStyle(color: secondary),
            ),
          SelectableText(p.id, style: const TextStyle(color: secondary)),
          const SizedBox(height: 22),
          FilledButton.icon(
            onPressed: () => Navigator.pop(context, true),
            icon: const Icon(Icons.center_focus_strong),
            label: const Text('Show on globe'),
          ),
        ],
      ),
    );
  }
}
