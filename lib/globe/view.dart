import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart' show PlatformViewHitTestBehavior;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../data/live_flights.dart';
import '../tracks/replay.dart';
import 'bridge.dart';
import 'layers.dart';

typedef Marker = ({String id, double lon, double lat, double? magnitude});

class GlobeView extends StatefulWidget {
  const GlobeView({
    super.key,
    required this.markers,
    required this.onPick,
    this.selected,
    this.layers,
    this.replay,
    this.onFlightPick,
    this.flights,
    this.onAircraftPick,
    this.initialPose,
    this.onCamera,
  });

  final List<Marker> markers;
  final MapLayers? layers;
  final Replay? replay;
  final VoidCallback? onFlightPick;
  final LiveFlights? flights;
  final ValueChanged<String>? onAircraftPick;
  final String? selected;
  final List<double>? initialPose;
  final ValueChanged<List<double>>? onCamera;
  final ValueChanged<String> onPick;

  @override
  State<GlobeView> createState() => GlobeViewState();
}

class GlobeViewState extends State<GlobeView> with WidgetsBindingObserver {
  MethodChannel? _channel;
  GlobeBridge? _bridge;
  Timer? _timeout;
  List<double>? _pose;
  int _revision = 0;
  int _generation = 0;
  bool _ready = false;
  bool _failed = false;
  bool _retried = false;
  Completer<Map<String, dynamic>>? _measurement;

  @visibleForTesting
  bool get ready => _ready;

  @visibleForTesting
  Future<Map<String, dynamic>> measureRoute() async {
    if (!_ready || _measurement != null) throw StateError('Globe is busy');
    final pending = _measurement = Completer<Map<String, dynamic>>();
    _send('measure');
    try {
      return await pending.future.timeout(const Duration(seconds: 20));
    } finally {
      _measurement = null;
    }
  }

  @override
  void initState() {
    super.initState();
    _pose = widget.initialPose;
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didUpdateWidget(GlobeView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.markers != oldWidget.markers ||
        widget.selected != oldWidget.selected) {
      _updateMarkers();
    }
  }

  void _connect(int id) {
    if (!mounted) return;
    final bridge = _bridge = GlobeBridge(id);
    final channel = _channel = MethodChannel('gdv/globe/$id');
    channel.setMethodCallHandler((call) async {
      if (!mounted || channel != _channel) return;
      if (call.method == 'failure') {
        if (!_retried) {
          _retried = true;
          _restart();
        } else {
          _fail();
        }
      } else if (call.method == 'event' && call.arguments is String) {
        final raw = call.arguments as String;
        final message = bridge.decode(raw);
        switch (message?['kind']) {
          case 'metrics':
            if (_measurement?.isCompleted == false) {
              _measurement!.complete(message!);
            }
          case 'ready':
            if (_ready || _failed) return;
            _timeout?.cancel();
            setState(() => _ready = true);
            if (_pose != null) _send('restore', {'pose': _pose});
            _updateMarkers();
            widget.layers?.connect((data) => _send('layer', data));
            widget.replay?.connect((data) => _send('flight', data));
            widget.flights?.connect((data) => _send('aircraft', data));
          case 'flight':
            if (_ready) widget.replay?.receive(message!);
          case 'flightPick':
            if (_ready && widget.replay?.accepts(message!) == true) {
              widget.onFlightPick?.call();
            }
          case 'aircraftPick':
            final id = widget.flights?.pick(message!);
            if (_ready && id != null) widget.onAircraftPick?.call(id);
          case 'aircraftRelease':
            if (_ready) widget.flights?.released(message!);
          case 'layer':
            if (_ready) widget.layers?.receive(message!);
          case 'pick':
            final id = bridge.pick(
              raw,
              _revision,
              widget.markers.map((m) => m.id).toSet(),
            );
            if (_ready && id != null) widget.onPick(id);
          case 'camera':
            final pose = bridge.camera(raw);
            if (_ready && pose != null) {
              _pose = pose;
              widget.onCamera?.call(pose);
            }
          case 'error':
            _fail();
        }
      }
    });
    _timeout = Timer(const Duration(seconds: 25), _fail);
    _invoke('open');
  }

  Future<void> _invoke(String method, [String? data]) async {
    final channel = _channel;
    try {
      await channel?.invokeMethod<void>(method, data);
    } on PlatformException {
      if (mounted && _channel == channel) _fail();
    } on MissingPluginException {
      if (mounted && _channel == channel) _fail();
    }
  }

  void _send(String kind, [Map<String, dynamic> data = const {}]) {
    if (!_ready) return;
    _invoke(
      'send',
      jsonEncode({'kind': kind, 'v': 1, 'session': _bridge!.session, ...data}),
    );
  }

  void _updateMarkers() {
    if (!_ready) return;
    _revision++;
    final rows = widget.markers;
    for (var start = 0; start == 0 || start < rows.length; start += 128) {
      _send('markers', {
        'first': start == 0,
        'last': start + 128 >= rows.length,
        'revision': _revision,
        'rows': [
          for (final m in rows.skip(start).take(128))
            [m.id, m.lon, m.lat, m.magnitude, widget.selected == m.id],
        ],
      });
    }
  }

  void alps() => _send('alps');
  void home() => _send('home');

  void focus(Marker marker) => _send('focus', {
    'lon': marker.lon,
    'lat': marker.lat,
    'animate': !MediaQuery.disableAnimationsOf(context),
  });

  void _disconnect() {
    widget.layers?.connect(null);
    widget.replay?.connect(null);
    widget.flights?.connect(null);
    _timeout?.cancel();
    _channel?.setMethodCallHandler(null);
    _channel = null;
    _ready = false;
  }

  void _fail() {
    if (!mounted) return;
    _disconnect();
    setState(() => _failed = true);
  }

  void _restart() {
    _disconnect();
    setState(() {
      _generation++;
      _failed = false;
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _invoke('resume');
    if (state == AppLifecycleState.paused) _invoke('pause');
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _disconnect();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    label: 'Earth globe',
    explicitChildNodes: true,
    child: Stack(
      fit: StackFit.expand,
      children: [
        if (!_failed && defaultTargetPlatform == TargetPlatform.android)
          ExcludeSemantics(
            child: PlatformViewLink(
              key: ValueKey(_generation),
              viewType: 'gdv/globe',
              surfaceFactory: (context, controller) => AndroidViewSurface(
                controller: controller as AndroidViewController,
                gestureRecognizers: {Factory(() => EagerGestureRecognizer())},
                hitTestBehavior: PlatformViewHitTestBehavior.opaque,
              ),
              onCreatePlatformView: (params) =>
                  PlatformViewsService.initExpensiveAndroidView(
                      id: params.id,
                      viewType: params.viewType,
                      layoutDirection: TextDirection.ltr,
                    )
                    ..addOnPlatformViewCreatedListener(
                      params.onPlatformViewCreated,
                    )
                    ..addOnPlatformViewCreatedListener(_connect)
                    ..create(),
            ),
          ),
        if (!_ready)
          Center(
            child: _failed
                ? TextButton.icon(
                    onPressed: () {
                      _retried = false;
                      _restart();
                    },
                    icon: const Icon(Icons.refresh),
                    label: const Text('Globe unavailable · Retry'),
                  )
                : const CircularProgressIndicator(
                    semanticsLabel: 'Loading globe',
                  ),
          ),
      ],
    ),
  );
}
