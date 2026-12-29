import 'package:material_ui/material_ui.dart';

import '../layers/flights.dart';
import 'events.dart';

/// Closes with true to follow the aircraft and false to release it.
class FlightDetails extends StatelessWidget {
  const FlightDetails(
    this.aircraft,
    this.report, {
    required this.now,
    this.following = false,
    super.key,
  });

  final Aircraft aircraft;
  final FlightReport report;
  final DateTime now;
  final bool following;

  String get _age {
    final age = now.difference(aircraft.observed);
    return age.inMinutes > 0
        ? '${age.inMinutes} min ago'
        : '${age.isNegative ? 0 : age.inSeconds} s ago';
  }

  String get _altitude {
    if (aircraft.grounded) return 'Altitude  On the ground';
    final metres = '${aircraft.altitude?.round()} m';
    return switch (aircraft.altitudeReference) {
      null => 'Altitude  Unknown',
      AltitudeReference.ellipsoid => 'GPS altitude  $metres',
      AltitudeReference.barometric => 'Pressure altitude  $metres',
    };
  }

  String get _motion {
    final speed = aircraft.speed;
    final direction = aircraft.direction;
    return 'Speed  ${speed == null ? 'Unknown' : '${(speed * 3.6).round()} km/h'}'
        '   Direction  ${direction == null ? 'Unknown' : '${direction.round() % 360}°'}';
  }

  @override
  Widget build(BuildContext context) {
    final stale = aircraft.stale(now);
    final area = report.area;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(22, 0, 22, 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Icons.flight, color: mint),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  '${stale ? 'Stale' : 'Observed'} · $_age',
                  style: TextStyle(color: stale ? amber : mint),
                ),
              ),
              IconButton(
                tooltip: 'Close details',
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            aircraft.callsign ??
                (aircraft.anonymous
                    ? 'Anonymous aircraft'
                    : 'Unnamed aircraft'),
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 8),
          Text(
            'Position from ${utc(aircraft.observed)}',
            style: const TextStyle(color: secondary),
          ),
          const Divider(height: 30),
          Text('Category  ${aircraft.category}'),
          Text(_altitude),
          Text(_motion),
          Text(
            'Latitude  ${aircraft.lat.toStringAsFixed(2)}°   '
            'Longitude  ${aircraft.lon.toStringAsFixed(2)}°',
          ),
          const Divider(height: 30),
          Text(
            'Coverage  Within ${area.radiusKm} km of ${area.lat}°, ${area.lon}°. '
            'Volunteer receivers leave gaps, so some aircraft are missing.',
            style: const TextStyle(color: secondary),
          ),
          if (report.truncated)
            Text(
              'Only the nearest ${report.aircraft.length} aircraft are shown.',
              style: const TextStyle(color: amber),
            ),
          if (report.omitted > 0)
            Text(
              '${report.omitted} aircraft sent no usable position.',
              style: const TextStyle(color: secondary),
            ),
          if (report.delayed)
            const Text(
              'The last refresh failed. This is an earlier report.',
              style: TextStyle(color: amber),
            ),
          const Text(
            'Source  adsb.lol · ODbL 1.0',
            style: TextStyle(color: secondary),
          ),
          const SizedBox(height: 22),
          FilledButton.icon(
            onPressed: () => Navigator.pop(context, !following),
            icon: Icon(following ? Icons.close : Icons.my_location),
            label: Text(following ? 'Stop following' : 'Follow'),
          ),
        ],
      ),
    );
  }
}
