import 'package:material_ui/material_ui.dart';

import '../globe/layers.dart';
import 'events.dart';

class MapPanel extends StatelessWidget {
  const MapPanel(this.layers, {super.key});
  final MapLayers layers;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: layers,
    builder: (context, _) => SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Map layers', style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 8),
          const Text(
            'The Natural Earth map works offline. Online layers send tile requests for the area you view to the listed providers.',
            style: TextStyle(color: secondary),
          ),
          const SizedBox(height: 10),
          option(
            MapLayer.satellite,
            'Satellite imagery',
            'NASA GIBS · Blue Marble',
            Icons.satellite_alt_outlined,
          ),
          option(
            MapLayer.terrain,
            '3D terrain',
            'Re:Earth · Mapterhorn',
            Icons.terrain_outlined,
          ),
          option(
            MapLayer.city,
            'Helsinki in 3D',
            'Offline · City of Helsinki, 2017',
            Icons.location_city_outlined,
            close: () => Navigator.pop(context),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: () => Navigator.pop(context, 'alps'),
            icon: const Icon(Icons.landscape_outlined),
            label: const Text('Visit the Alps'),
          ),
        ],
      ),
    ),
  );
  Widget option(
    MapLayer id,
    String title,
    String source,
    IconData icon, {
    VoidCallback? close,
  }) {
    final status = layers.status(id);
    final state = switch (status) {
      LayerStatus.loading => 'Loading…',
      LayerStatus.failed when id == MapLayer.city =>
        'Local 3D data unavailable or over budget',
      LayerStatus.failed => 'Unavailable · using base map. Switch on to retry.',
      LayerStatus.active => 'On',
      LayerStatus.off => 'Off',
    };
    return SwitchListTile(
      contentPadding: EdgeInsets.zero,
      secondary: Icon(icon, color: mint),
      title: Text(title),
      subtitle: Text(
        '$source\n$state',
        style: TextStyle(
          color: status == LayerStatus.failed ? amber : secondary,
        ),
      ),
      value: layers.enabled(id),
      onChanged: (value) {
        layers.set(id, value);
        if (value) close?.call();
      },
    );
  }
}
