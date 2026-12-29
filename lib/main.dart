import 'dart:async';

import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:material_ui/material_ui.dart';

import 'data/cache.dart';
import 'data/gateway.dart';
import 'data/provider_settings.dart';
import 'data/refresh.dart';
import 'globe/view.dart';
import 'globe/layers.dart';
import 'ui/map_style.dart';
import 'ui/providers.dart';
import 'ui/replay_session.dart';
import 'layers/quakes.dart';
import 'ui/events.dart';
import 'ui/sources.dart';
import 'ui/track_card.dart';
import 'tracks/replay.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final cache = await Cache.open();
  final saved = await cache?.readState();
  final day = await cache?.readDay(DateTime.now());
  runApp(
    MainApp(
      cache: cache,
      saved: saved,
      restored: day,
      sample: saved?.sample ?? false,
    ),
  );
}

class MainApp extends StatelessWidget {
  const MainApp({
    super.key,
    this.sample = false,
    this.load = fetchDay,
    this.replayRequest = ReplayRequest.new,
    this.loadReplay =
        kDebugMode && const bool.fromEnvironment('GDV_LOCAL_REPLAY')
        ? fetchLocalReplay
        : null,
    this.cache,
    this.saved,
    this.restored,
  });
  final bool sample;
  final Future<String> Function() load;
  final RequestFactory replayRequest;
  final Future<ReplaySnapshot> Function(String)? loadReplay;
  final Cache? cache;
  final ViewState? saved;
  final Day? restored;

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
      bottomSheetTheme: const BottomSheetThemeData(modalBackgroundColor: panel),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(minimumSize: const Size(48, 50)),
      ),
    ),
    home: Explorer(this),
  );
}

class Explorer extends StatefulWidget {
  const Explorer(this.settings, {super.key});
  final MainApp settings;
  @override
  State<Explorer> createState() => _ExplorerState();
}

class _ExplorerState extends State<Explorer> with WidgetsBindingObserver {
  final replay = Replay();
  final layers = MapLayers();
  final globe = GlobalKey<GlobeViewState>();
  late final Feed feed;
  late final ProviderSettings providers;
  String? selected;
  List<double>? pose;
  bool showing = false;
  int _replayRequest = 0;
  bool _loadingReplay = false;
  bool _needsSession = false;
  String? _replayError;
  Timer? _cooldown;
  List<Quake>? previous;
  List<Marker> markers = const [];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final config = widget.settings;
    providers = ProviderSettings(request: config.replayRequest);
    selected = config.saved?.selected;
    pose = config.saved?.pose;
    feed = Feed(
      sample: config.sample,
      load: config.load,
      onAccepted: config.cache?.saveDay,
    );
    if (config.restored case final day?) feed.restore(day);
    feed.setVisible(config.saved?.visible ?? true);
    feed.refresh();
    feed.addListener(_changed);
  }

  void _changed() => setState(() {});
  void _save() => widget.settings.cache?.saveState(
    visible: feed.visible,
    sample: feed.sample,
    selected: selected,
    pose: pose,
  );

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) feed.setForeground(true);
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      if (_loadingReplay) setState(_cancelReplayRequest);
      if (replay.playing) replay.togglePlay();
      feed.setForeground(false);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _cooldown?.cancel();
    providers.disconnect();
    replay.dispose();
    layers.dispose();
    feed.dispose();
    super.dispose();
  }

  Future<T?> sheet<T>(WidgetBuilder builder) async {
    if (showing) return null;
    showing = true;
    try {
      return await showModalBottomSheet<T>(
        context: context,
        useSafeArea: true,
        showDragHandle: true,
        isScrollControlled: true,
        builder: (context) => SafeArea(
          top: false,
          child: ListenableBuilder(
            listenable: feed,
            builder: (context, _) => builder(context),
          ),
        ),
      );
    } finally {
      showing = false;
    }
  }

  void _cancelReplayRequest() {
    providers.discardTest();
    _replayRequest++;
    _loadingReplay = false;
    _replayError = null;
  }

  Future<void> _loadFlight() async {
    final service = providers.active;
    String? code;
    if (service == null) {
      code = await askReplaySession(context);
      if (!mounted || code == null) return;
    }
    final request = ++_replayRequest;
    setState(() => _loadingReplay = true);
    try {
      final snapshot = code == null
          ? await providers.load()
          : await widget.settings.loadReplay!(code);
      if (mounted && request == _replayRequest && snapshot != null) {
        _startFlight(snapshot);
      }
    } on Exception catch (error) {
      if (!mounted || request != _replayRequest) return;
      setState(() {
        _loadingReplay = false;
        _needsSession =
            service != null &&
            error is ReplayRefused &&
            (error.status == 401 || error.status == 403);
        final action = _needsSession ? 'Settings' : 'Retry';
        _replayError = switch (error) {
          ReplayRefused(status: 401) => 'Session expired or invalid · $action',
          ReplayRefused(status: 403) => 'Replay access denied · $action',
          _ =>
            service == null
                ? 'Local replay unavailable · Retry'
                : 'Service unavailable · Retry',
        };
        if (error case ReplayRefused(
          status: 429,
          retrySeconds: final seconds?,
        )) {
          _cooldown = Timer(Duration(seconds: seconds), () {
            setState(() => _cooldown = null);
          });
          _replayError = null;
        }
      });
    }
  }

  void _startFlight([ReplaySnapshot? snapshot]) {
    if (_loadingReplay || (_replayError != null && !_needsSession)) {
      setState(_cancelReplayRequest);
    }
    if (layers.enabled(MapLayer.city)) layers.set(MapLayer.city, false);
    replay.start(
      follow: !MediaQuery.disableAnimationsOf(context),
      snapshot: snapshot,
    );
  }

  void _flightDetails() {
    if (replay.visible && !showing) {
      sheet<void>((_) => TrackDetails(replay, service: providers.active));
    }
  }

  Future<void> settings() async {
    if (showing) return;
    showing = true;
    final previous = providers.active;
    if (_loadingReplay) setState(_cancelReplayRequest);
    try {
      final sample = await Navigator.push<bool>(
        context,
        MaterialPageRoute(
          builder: (_) => Providers(providers, sample: feed.sample),
        ),
      );
      if (!mounted) return;
      providers.discardTest();
      if (previous != providers.active) {
        _cooldown?.cancel();
        _cooldown = null;
        _needsSession = false;
        if (replay.snapshot != null) replay.hide();
        setState(_cancelReplayRequest);
      }
      if (sample != null) {
        _selectFeed(sample);
      }
    } finally {
      showing = false;
    }
  }

  Future<void> maps() async {
    final tour = await sheet<String>((_) => MapPanel(layers));
    if (mounted && tour == 'alps') globe.currentState?.alps();
  }

  Future<void> sources() async {
    final sample = await sheet<bool>((_) => Sources(feed));
    if (!mounted || sample == null) return;
    _selectFeed(sample);
  }

  void _selectFeed(bool sample) {
    selected = null;
    feed.setSample(sample);
    _save();
  }

  Future<void> browse() async {
    final id = await sheet<String>((_) => EventList(feed.events, feed.status));
    if (mounted && id != null) pick(id);
  }

  Quake? findEvent(String id) =>
      feed.events.where((e) => e.point.id == id).firstOrNull;
  Future<void> pick(String id) async {
    if (showing || !feed.visible || findEvent(id) == null) return;
    setState(() => selected = id);
    _save();
    final focus = await sheet<bool>((context) {
      final event = findEvent(id);
      if (event == null) {
        return const Padding(
          padding: EdgeInsets.all(24),
          child: Text('This event is no longer in the daily feed.'),
        );
      }
      return EventDetails(event, feed.status, fetched: feed.day?.fetched);
    });
    final event = findEvent(id);
    if (mounted && focus == true && event != null) {
      globe.currentState?.focus(event.point);
    }
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final wide = size.aspectRatio > 1.25 && size.width > 580;
    if (!identical(previous, feed.events)) {
      previous = feed.events;
      markers = feed.events.map((e) => e.point).toList(growable: false);
    }
    return Scaffold(
      appBar: AppBar(
        leading: const Icon(Icons.public_rounded, color: mint, size: 30),
        titleSpacing: 0,
        centerTitle: false,
        title: const FittedBox(
          child: Text(
            'Gods Dart View',
            style: TextStyle(fontWeight: FontWeight.w600, letterSpacing: -0.6),
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Map layers',
            onPressed: maps,
            icon: const Icon(Icons.layers_outlined),
          ),
          IconButton(
            tooltip: 'Reset globe',
            onPressed: () => globe.currentState?.home(),
            icon: const Icon(Icons.center_focus_strong),
          ),
          IconButton(
            tooltip: 'Sources and credits',
            onPressed: sources,
            icon: const Icon(Icons.info_outline),
          ),
          IconButton(
            tooltip: 'Settings',
            onPressed: settings,
            icon: const Icon(Icons.settings_outlined),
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
                layers: layers,
                replay: replay,
                onFlightPick: _flightDetails,
                markers: feed.visible ? markers : const [],
                selected: selected,
                onPick: pick,
                initialPose: pose,
                onCamera: (value) {
                  if (layers.enabled(MapLayer.city)) return;
                  pose = value;
                  _save();
                },
              ),
            ),
            ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: wide ? size.height : size.height * 0.46,
                maxWidth: wide ? 340 : size.width,
              ),
              child: SingleChildScrollView(child: controls()),
            ),
          ],
        ),
      ),
    );
  }

  Widget controls() => Container(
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
        TrackCard(
          replay,
          onStart: _startFlight,
          onOpen: _flightDetails,
          serviceAction:
              providers.active == null && widget.settings.loadReplay == null
              ? null
              : TextButton.icon(
                  onPressed: _loadingReplay || _cooldown != null
                      ? null
                      : _needsSession
                      ? settings
                      : _loadFlight,
                  icon: const Icon(Icons.flight),
                  label: Text(
                    _loadingReplay
                        ? 'Loading replay…'
                        : _cooldown != null
                        ? 'Rate limited · Please wait'
                        : _replayError ??
                              (providers.active == null
                                  ? 'Play local replay'
                                  : 'Play service replay'),
                  ),
                ),
        ),
        const Divider(height: 14, color: Color(0xFF2D4257)),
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
                value: feed.visible,
                onChanged: (value) {
                  feed.setVisible(value);
                  _save();
                },
              ),
            ),
          ],
        ),
        if (feed.visible) ...[
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Semantics(
                  liveRegion: true,
                  child: Text(
                    feed.status,
                    style: TextStyle(
                      height: 1.45,
                      color: feed.stale ? amber : secondary,
                    ),
                  ),
                ),
              ),
              if (!feed.sample)
                IconButton(
                  tooltip: 'Refresh earthquakes',
                  onPressed: feed.loading ? null : feed.refresh,
                  icon: const Icon(Icons.refresh_rounded),
                ),
              IconButton.filledTonal(
                tooltip: 'Browse earthquakes',
                onPressed: feed.events.isEmpty ? null : browse,
                icon: const Icon(Icons.format_list_bulleted_rounded),
              ),
            ],
          ),
          if (!feed.sample && feed.day == null && !feed.loading)
            TextButton(
              onPressed: sources,
              child: const Text('Try sample data'),
            ),
        ],
      ],
    ),
  );
}
