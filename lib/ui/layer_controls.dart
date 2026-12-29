import 'package:material_ui/material_ui.dart';

import 'events.dart';

/// Switch, status and list for one data layer in the control panel.
class LayerControls extends StatelessWidget {
  const LayerControls({
    required this.icon,
    required this.title,
    required this.visible,
    required this.onVisible,
    required this.status,
    required this.stale,
    required this.onBrowse,
    this.onRefresh,
    this.canRefresh = true,
    this.footer,
    super.key,
  });

  final Widget icon;
  final String title;
  final bool visible;
  final ValueChanged<bool> onVisible;
  final String status;
  final bool stale;

  /// Null disables the list, for example while it is empty.
  final VoidCallback? onBrowse;

  /// Null disables the refresh button while a request is running.
  final VoidCallback? onRefresh;
  final bool canRefresh;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final name = title.toLowerCase();
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            icon,
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                title,
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 19,
                ),
              ),
            ),
            Semantics(
              label: 'Show $name',
              child: Switch(value: visible, onChanged: onVisible),
            ),
          ],
        ),
        if (visible) ...[
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Semantics(
                  liveRegion: true,
                  child: Text(
                    status,
                    style: TextStyle(
                      height: 1.45,
                      color: stale ? amber : secondary,
                    ),
                  ),
                ),
              ),
              if (canRefresh)
                IconButton(
                  tooltip: 'Refresh $name',
                  onPressed: onRefresh,
                  icon: const Icon(Icons.refresh_rounded),
                ),
              IconButton.filledTonal(
                tooltip: 'Browse $name',
                onPressed: onBrowse,
                icon: const Icon(Icons.format_list_bulleted_rounded),
              ),
            ],
          ),
          ?footer,
        ],
      ],
    );
  }
}
