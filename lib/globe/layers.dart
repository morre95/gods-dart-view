import 'package:flutter/foundation.dart';

enum MapLayer { satellite, terrain, city }

enum LayerStatus { off, loading, active, failed }

class MapLayers extends ChangeNotifier {
  final _states = <MapLayer, LayerStatus>{};
  final _revisions = <MapLayer, int>{};
  ValueChanged<Map<String, Object>>? _send;

  LayerStatus status(MapLayer layer) => _states[layer] ?? LayerStatus.off;
  bool enabled(MapLayer layer) => switch (status(layer)) {
    LayerStatus.loading || LayerStatus.active => true,
    _ => false,
  };

  void connect(ValueChanged<Map<String, Object>>? send) {
    _send = send;
    if (send != null) {
      for (final layer in MapLayer.values.where(enabled)) {
        set(layer, true);
      }
    }
  }

  void set(MapLayer layer, bool value) {
    final revision = (_revisions[layer] ?? 0) + 1;
    _revisions[layer] = revision;
    _states[layer] = value ? LayerStatus.loading : LayerStatus.off;
    _send?.call({'layer': layer.name, 'revision': revision, 'enabled': value});
    notifyListeners();
  }

  void receive(Map<String, dynamic> message) {
    final layer = MapLayer.values
        .where((e) => e.name == message['layer'])
        .firstOrNull;
    final next = LayerStatus.values
        .where((e) => e.name == message['status'])
        .firstOrNull;
    if (layer == null ||
        next == null ||
        !enabled(layer) ||
        message['revision'] != _revisions[layer]) {
      return;
    }
    if (status(layer) == next) return;
    _states[layer] = next;
    notifyListeners();
  }
}
