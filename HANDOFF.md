# Gods Dart View handoff

**29 December 2026** · Android prototype `0.1.0+1` · [Plan](tasks/plan.md) · [Checklist](tasks/todo.md) · [Build guide](docs/android.md)

[PR #1](https://github.com/morre95/gods-dart-view/pull/1) contains task 11. Task 12 is on the separate local branch `feature/provider-access`, based on `904b0b7` from that PR. Tasks 01–10 have working prototypes, with device checks still open. **Next is [task 12a, run an independent service](tasks/todo.md#12a-run-an-independent-service).**

## What works

- The bundled Natural Earth globe works offline. Earthquakes come directly from USGS. The event list, marker selection, freshness labels and last good snapshot work independently of the optional map layers.
- Tap **Map layers** in the top bar, immediately left of the crosshair. Enable **3D terrain** and **Satellite imagery** online, wait for **On**, then tap **Visit the Alps**. If a layer reports **Unavailable**, retry its switch after reconnecting.
- For offline buildings, turn on **Helsinki in 3D**. The licensed sample covers a few blocks around Senate Square. Starting the flight closes the city view. Keep the [city data notice](globe/helsinki/NOTICE.md) with the assets.
- **Flight replay** follows a simulated Pacific crossing for 40 seconds. Tap the aircraft for details, drag to release the camera, and use the tracking button to follow again. The user confirmed the earthquake switch and simulated tracking work as expected. Live aircraft positions are still future work.
- **Play local replay** appears in a debug build with `--dart-define=GDV_LOCAL_REPLAY=true`. The [service guide](service/README.md) covers temporary session codes, startup, quotas, the v1 contract and Android port forwarding. GDV 02 uses the local service. GDV 01 remains bundled. The normal launcher and integration test use different session setups.

See [screenshots and layer behavior](docs/maps-and-motion.md) and [provider research](tasks/sources.md).

## Where to start next

1. Read tasks 12a–12c. Start with a clean checkout and a failing configuration test. Document an example with empty secret fields, key rotation and removal, and how to disable only the affected adapter when a key is absent.
2. Verify a second fixture instance without maintainer infrastructure. The current CLI supports one 15-minute local session. Quotas and in-flight reads are scoped to one process. Keep the fixture on loopback.
3. Keep private credentials on the service. Check provider terms before adding live feeds. No live upstream, paid provider or shared hosting budget has been approved.

Use the repository skills for incremental implementation and testing. Check uncertain reference behavior with REA and current library documentation with Context7. Update the checklist with what was actually tested.

## Code and verification

| Area | Entry points |
| --- | --- |
| Flutter UI and state | [App](lib/main.dart), [map switches](lib/ui/map_style.dart), [replay controls](lib/tracks/replay.dart) |
| Globe and motion | [WebView bridge](lib/globe/view.dart), [Cesium scene](globe/scene.js), [timed fixes](globe/tracks.mjs), [camera follow](globe/follow.js) |
| Data and recovery | [USGS parser](lib/layers/quakes.dart), [refresh](lib/data/refresh.dart), [cache](lib/data/cache.dart) |
| Local replay | [Service](service/lib/snapshots.dart), [client](lib/data/gateway.dart), [Android test](integration_test/local_replay_test.dart) |
| Access controls | [Sessions](service/lib/access.dart), [quotas](service/lib/budget.dart), [provider](service/lib/provider.dart), [session prompt](lib/ui/replay_session.dart) |

Use the [clean checkout commands](docs/android.md#build-from-a-checkout). Run `npm ci --prefix globe --ignore-scripts` before the Android build. Rebuild the APK after changes under `globe/` and after running integration tests.

Both analyzers and 53 checks passed on the task 12 branch, covering 28 Flutter, ten JavaScript, three Android host and 12 Dart service tests. All four [Android integration cases](integration_test/) passed on the Android 16 emulator. The [local replay and disconnected checks](service/README.md#verification-on-29-december-2026) also passed on a Samsung SM-S921B with an isolated debug package. The regular debug APK was rebuilt afterward. No signed release was made.

**Open verification** includes [task 04 physical-device profiling](docs/device-results.md#physical-phone-gate), TalkBack, touch gestures, marker heights on steep slopes and real renderer loss. The software emulator missed the proposed frame-time targets. Record phone model, GPU, OS, WebView, results and date before making a renderer decision. GitHub Releases remains the planned distribution channel.
