import 'package:material_ui/material_ui.dart';

import 'globe/view.dart';
import 'layers/quakes.dart';
import 'ui/events.dart';

void main() => runApp(const MainApp());

class MainApp extends StatelessWidget {
  const MainApp({super.key, this.sample = true});
  final bool sample;

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Gods Dart View',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      colorScheme: ColorScheme.fromSeed(
        seedColor: mint,
        brightness: Brightness.dark,
      ).copyWith(primary: mint, surface: panel),
      scaffoldBackgroundColor: const Color(0xFF060F19),
      appBarTheme: const AppBarTheme(backgroundColor: Color(0xFF060F19)),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(minimumSize: const Size(48, 50)),
      ),
    ),
    home: Explorer(sample: sample),
  );
}

class Explorer extends StatefulWidget {
  const Explorer({super.key, required this.sample});
  final bool sample;
  @override
  State<Explorer> createState() => _ExplorerState();
}

class _ExplorerState extends State<Explorer> {
  final globe = GlobalKey<GlobeViewState>();
  String? selected;
  bool showing = false;
  bool visible = true;
  List<Quake> get events => widget.sample ? samples : [];
  String get status => 'Sample · ${events.length} events';

  Future<T?> sheet<T>(Widget child) => showModalBottomSheet<T>(
    context: context,
    useSafeArea: true,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (context) => SafeArea(top: false, child: child),
  );

  Future<void> browse() async {
    if (showing) return;
    showing = true;
    final id = await sheet<String>(EventList(events, status));
    showing = false;
    if (mounted && id != null) pick(id);
  }

  Future<void> pick(String id) async {
    if (showing || !visible) return;
    final event = events.where((e) => e.point.id == id).firstOrNull;
    if (event == null) return;
    showing = true;
    setState(() => selected = id);
    final focus = await sheet<bool>(EventDetails(event, status));
    showing = false;
    if (mounted && focus == true) globe.currentState?.focus(event.point);
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).aspectRatio > 1.25;
    final controls = Container(
      decoration: BoxDecoration(
        color: panel,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0xFF23374A)),
      ),
      padding: const EdgeInsets.all(16),
      margin: const EdgeInsets.all(14),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              const Icon(Icons.monitor_heart_outlined, color: amber, size: 28),
              const SizedBox(width: 12),
              const Expanded(
                child: Text(
                  'Earthquakes',
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 19),
                ),
              ),
              Semantics(
                label: 'Show earthquakes',
                child: Switch(
                  value: visible,
                  onChanged: (value) => setState(() => visible = value),
                ),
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
                      style: const TextStyle(color: secondary),
                    ),
                  ),
                ),
                IconButton.filledTonal(
                  tooltip: 'Browse earthquakes',
                  onPressed: browse,
                  icon: const Icon(Icons.format_list_bulleted_rounded),
                ),
              ],
            ),
          ],
        ],
      ),
    );
    return Scaffold(
      appBar: AppBar(
        leading: const Icon(Icons.public_rounded, color: mint, size: 30),
        titleSpacing: 0,
        centerTitle: false,
        title: const Text(
          'Gods Dart View',
          style: TextStyle(fontWeight: FontWeight.w600, letterSpacing: -0.6),
        ),
        actions: [
          IconButton(
            tooltip: 'Reset globe',
            onPressed: () => globe.currentState?.home(),
            icon: const Icon(Icons.center_focus_strong),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: SafeArea(
        child: Flex(
          direction: wide ? Axis.horizontal : Axis.vertical,
          children: [
            Expanded(
              child: GlobeView(
                key: globe,
                markers: visible
                    ? events.map((e) => e.point).toList()
                    : const [],
                selected: selected,
                onPick: pick,
              ),
            ),
            SizedBox(
              width: wide ? 315 : null,
              child: SingleChildScrollView(child: controls),
            ),
          ],
        ),
      ),
    );
  }
}
