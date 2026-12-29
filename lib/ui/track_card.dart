import 'package:material_ui/material_ui.dart';

import '../data/gateway.dart';
import '../tracks/replay.dart';
import 'events.dart';

class TrackCard extends StatelessWidget {
  const TrackCard(
    this.track, {
    required this.onOpen,
    required this.onStart,
    this.serviceAction,
    super.key,
  });
  final Replay track;
  final VoidCallback onOpen;
  final VoidCallback onStart;
  final Widget? serviceAction;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: track,
    builder: (context, _) {
      if (!track.visible) {
        final offline = Row(
          children: [
            const Icon(Icons.flight_takeoff, color: mint, size: 28),
            const SizedBox(width: 12),
            const Expanded(
              child: Text(
                'Flight replay',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
              ),
            ),
            const Text('Sample', style: TextStyle(color: secondary)),
            IconButton(
              tooltip: 'Play sample flight',
              onPressed: onStart,
              icon: const Icon(Icons.play_circle_outline, color: mint),
            ),
          ],
        );
        return serviceAction == null
            ? offline
            : Column(children: [offline, ?serviceAction]);
      }
      final state = track.finished
          ? 'Finished'
          : track.playing
          ? 'Playing'
          : 'Paused';
      final seconds = track.elapsed.floor().toString().padLeft(2, '0');
      return Column(
        children: [
          Row(
            children: [
              const Icon(Icons.flight_takeoff, color: mint, size: 28),
              const SizedBox(width: 12),
              Expanded(
                child: TextButton(
                  style: TextButton.styleFrom(
                    alignment: Alignment.centerLeft,
                    padding: EdgeInsets.zero,
                  ),
                  onPressed: onOpen,
                  child: Text(
                    track.snapshot == null
                        ? 'Simulated flight · GDV 01'
                        : 'Simulated replay · GDV 02',
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Hide flight',
                onPressed: track.hide,
                icon: const Icon(Icons.close),
              ),
            ],
          ),
          LinearProgressIndicator(
            value: track.elapsed / Replay.duration,
            color: mint,
            semanticsLabel: 'Flight replay progress',
          ),
          Row(
            children: [
              Expanded(
                child: Text(
                  '$state · 0:$seconds / 0:40',
                  style: const TextStyle(color: secondary),
                ),
              ),
              IconButton(
                tooltip: track.following ? 'Release camera' : 'Follow flight',
                onPressed: () => track.follow(!track.following),
                icon: Icon(
                  track.following ? Icons.gps_fixed : Icons.gps_not_fixed,
                  color: track.following ? mint : secondary,
                ),
              ),
              IconButton(
                tooltip: track.finished
                    ? 'Replay flight'
                    : track.playing
                    ? 'Pause flight'
                    : 'Resume flight',
                onPressed: track.togglePlay,
                icon: Icon(
                  track.finished
                      ? Icons.replay
                      : track.playing
                      ? Icons.pause_circle_outline
                      : Icons.play_circle_outline,
                  color: mint,
                ),
              ),
            ],
          ),
        ],
      );
    },
  );
}

class TrackDetails extends StatelessWidget {
  const TrackDetails(this.track, {this.service, super.key});
  final Replay track;
  final Destination? service;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: track,
    builder: (context, _) => SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(22, 0, 22, 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            track.snapshot == null
                ? 'GDV 01 · Pacific crossing'
                : 'GDV 02 · Pacific crossing',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 8),
          Text(
            track.snapshot == null
                ? 'Simulated · Offline replay'
                : service == null
                ? 'Simulated · Local replay'
                : service!.mode == ServiceMode.shared
                ? 'Simulated · Shared service'
                : 'Simulated · Self-hosted service',
            style: const TextStyle(color: mint),
          ),
          const SizedBox(height: 14),
          const Text(
            'This fictional flight crosses the international date line. Nine timed positions cover two hours of travel in 40 seconds. Positions between them are interpolated.',
          ),
          const Divider(height: 28),
          if (track.lon != null && track.lat != null)
            Text(
              'Latitude ${track.lat!.toStringAsFixed(2)}°   Longitude ${track.lon!.toStringAsFixed(2)}°',
            ),
          const Text('Altitude 10,800 m · 180× playback'),
          if (track.snapshot case final snapshot?) ...[
            const Divider(height: 28),
            if (service != null) Text(service!.origin.toString()),
            Text(
              '${service == null ? "Local" : "Service"} fixture · Revision ${snapshot.revision}',
            ),
            const Text('40–60° N · 160° E to 160° W'),
            Text('Replay ends  ${utc(snapshot.timestamp)}'),
            Text('Fetched  ${utc(snapshot.fetched)}'),
          ],
          const SizedBox(height: 16),
          FilledButton(
            onPressed: () {
              track.follow(!track.following);
              Navigator.pop(context);
            },
            child: Text(track.following ? 'Release camera' : 'Follow flight'),
          ),
        ],
      ),
    ),
  );
}
