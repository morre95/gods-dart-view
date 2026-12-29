# Gods Dart View handoff

**29 December 2026** · Android prototype `0.1.0+1` · [Plan](tasks/plan.md) · [Checklist](tasks/todo.md) · [Build guide](docs/android.md)

Resume from `main`. The maps and motion work through `57f77db` is merged. Tasks 01–10 have working prototypes, with device checks still open. **The next implementation task is [11, a bounded sample feed](tasks/todo.md#data-service).** There is no backend yet.

## What works

- The bundled Natural Earth globe works offline. Earthquakes come directly from USGS. The event list, marker selection, freshness labels and last good snapshot work independently of the optional map layers.
- Tap **Map layers** in the top bar, immediately left of the crosshair. Enable **3D terrain** and **Satellite imagery** online, wait for **On**, then tap **Visit the Alps**. If a layer reports **Unavailable**, retry its switch after reconnecting.
- For offline buildings, turn on **Helsinki in 3D**. The licensed sample covers a few blocks around Senate Square. Starting the flight closes the city view. Keep the [city data notice](globe/helsinki/NOTICE.md) with the assets.
- **Flight replay** follows a simulated Pacific crossing for 40 seconds. Tap the aircraft for details, drag to release the camera, and use the tracking button to follow again. The user confirmed the earthquake switch and simulated tracking work as expected. Live aircraft positions are still future work.

See [screenshots and layer behavior](docs/maps-and-motion.md) and [provider research](tasks/sources.md).

## Where to start next

1. Read tasks 05, 10 and 11 in the checklist. Start with a failing test for a local Dart service in `service/` that returns a fixed aircraft fixture for a bounded area. Test date-line bounds, empty results, maximum row count, malformed requests, unknown providers and arbitrary URLs.
2. Return a versioned snapshot with source, timestamp, revision and extent. Connect a Dart client in `lib/data/gateway.dart`. Mark the fixture as replay and keep offline playback and direct USGS access working when the service is absent.
3. Leave private credentials on the service. Tasks 12–12c cover access controls and optional self-hosted or shared connections. Check provider terms before adding live feeds. No paid provider or shared hosting budget has been approved.

Use the repository skills for incremental implementation and testing. Check uncertain reference behavior with REA and current library documentation with Context7. Update the checklist with what was actually tested.

## Code and verification

| Area | Entry points |
| --- | --- |
| Flutter UI and state | [App](lib/main.dart), [map switches](lib/ui/map_style.dart), [replay controls](lib/tracks/replay.dart) |
| Globe and motion | [WebView bridge](lib/globe/view.dart), [Cesium scene](globe/scene.js), [timed fixes](globe/tracks.mjs), [camera follow](globe/follow.js) |
| Data and recovery | [USGS parser](lib/layers/quakes.dart), [refresh](lib/data/refresh.dart), [cache](lib/data/cache.dart) |

Use the [clean checkout commands](docs/android.md#build-from-a-checkout). Run `npm ci --prefix globe --ignore-scripts` before the Android build. Rebuild the APK after changes under `globe/` and after running integration tests.

Static analysis and 29 checks passed on merged code, covering 17 Flutter, nine JavaScript and three Android host tests. Both [Android integration tests](integration_test/) also passed on the Android 16 emulator during feature development. A clean debug APK installed and launched. No signed release was made.

**Open verification** includes [task 04 physical-device profiling](docs/device-results.md#physical-phone-gate), TalkBack, touch gestures, marker heights on steep slopes and real renderer loss. The software emulator missed the proposed frame-time targets. Record phone model, GPU, OS, WebView, results and date before making a renderer decision. GitHub Releases remains the planned distribution channel.
