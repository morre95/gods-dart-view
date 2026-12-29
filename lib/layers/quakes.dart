import '../globe/view.dart';

class Quake {
  const Quake(this.point, this.place, this.depthKm, this.occurred);
  final Marker point;
  final String place;
  final double depthKm;
  final DateTime? occurred;

  String get magnitude => point.magnitude?.toStringAsFixed(1) ?? '—';
}

const samples = [
  Quake(
    (id: 'sample-1', lon: -117.0, lat: 24.0, magnitude: 4.0),
    'Baja California',
    12.5,
    null,
  ),
  Quake(
    (id: 'sample-2', lon: -149.0, lat: 61.0, magnitude: 5.2),
    'Southern Alaska',
    34,
    null,
  ),
  Quake(
    (id: 'sample-3', lon: -71.0, lat: -28.0, magnitude: 3.1),
    'Northern Chile',
    8,
    null,
  ),
];
