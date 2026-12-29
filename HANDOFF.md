# Gods Dart View handoff

**29 December 2026** · Android prototype `0.1.0+1` · [Plan](tasks/plan.md) · [Checklist](tasks/todo.md) · [Build guide](docs/android.md)

**Task 13, track civil aircraft, is ready for review** on `feature/live-civil-aircraft`, based on `main`. Its first part is merged through [PR #5](https://github.com/morre95/gods-dart-view/pull/5). Tasks 11–12c are merged through [PR #1](https://github.com/morre95/gods-dart-view/pull/1), [PR #2](https://github.com/morre95/gods-dart-view/pull/2), [PR #3](https://github.com/morre95/gods-dart-view/pull/3) and [PR #4](https://github.com/morre95/gods-dart-view/pull/4).

## What works

- The bundled Natural Earth globe works offline. Earthquakes come directly from USGS. The event list, marker selection, freshness labels and last good snapshot work independently of the optional map layers.
- Tap **Map layers** in the top bar, immediately left of the crosshair. Enable **3D terrain** and **Satellite imagery** online, wait for **On**, then tap **Visit the Alps**. If a layer reports **Unavailable**, retry its switch after reconnecting.
- For offline buildings, turn on **Helsinki in 3D**. The licensed sample covers a few blocks around Senate Square. Starting the flight closes the city view. Keep the [city data notice](globe/helsinki/NOTICE.md) with the assets.
- **Flight replay** follows a simulated Pacific crossing for 40 seconds. Tap the aircraft for details, drag to release the camera, and use the tracking button to follow again. The user confirmed the earthquake switch and simulated tracking work as expected.
- **Live aircraft** shows observed adsb.lol reports through a connected service. The operator [chooses one area](service/README.md#live-flights) and the user switches the layer on. The [feed notes](docs/feeds.md) cover terms, limits and the phone results.
- **Settings → Data providers** lets you [test a connection](docs/providers.md) and enable GDV 02. Use trusted HTTPS for remote services. In a normal debug build, the self-hosted mode also accepts the USB loopback sample. Editing the destination drops the entered code. Disconnecting cancels the request and removes the service flight. The app keeps the session in memory only.
- **Play local replay** appears in a debug build with `--dart-define=GDV_LOCAL_REPLAY=true`. The [service guide](service/README.md) covers temporary session codes, startup, quotas, the v1 contract and Android port forwarding. GDV 02 uses the local service. GDV 01 remains bundled. The normal launcher and integration test use different session setups.
- The [example configuration](service/.env.example) contains blank secret fields. Start the regular service with `dart run bin/server.dart --env-file .env` from `service/`. The optional keyed demo is simulated. For another self-hosted instance, match `GDV_PORT`, the USB mapping and the address in Settings. Only the separate **Play local replay** prompt uses the build-time `GDV_REPLAY_PORT`.
- The [shared service check](docs/shared-service.md) uses a second loopback instance with a temporary HTTPS relay. `GDV_GUEST_SESSION` adds a second user who can access only the ordinary fixture. `GDV_READ_LIMIT` caps provider reads per minute across users and adapters. Shared mode always requires trusted HTTPS. There is no public operator.

See [screenshots and layer behavior](docs/maps-and-motion.md) and [provider research](tasks/sources.md).

## Task 14 · Reported military aircraft

Start from [task 14](tasks/todo.md#14-distinguish-reported-military-aircraft). It builds on the task 13 feed, card and list. Keep unknown categories unknown.

Use the repository skills for incremental implementation and testing. Check uncertain reference behavior with REA and current library documentation with Context7. Update the checklist with what was actually tested.

## Code and verification

| Area | Entry points |
| --- | --- |
| Flutter UI and state | [App](lib/main.dart), [map switches](lib/ui/map_style.dart), [replay controls](lib/tracks/replay.dart) |
| Globe and motion | [WebView bridge](lib/globe/view.dart), [Cesium scene](globe/scene.js), [timed fixes](globe/tracks.mjs), [camera follow](globe/follow.js) |
| Data and recovery | [USGS parser](lib/layers/quakes.dart), [refresh](lib/data/refresh.dart), [cache](lib/data/cache.dart) |
| Local replay | [Service](service/lib/snapshots.dart), [client](lib/data/gateway.dart), [Android test](integration_test/local_replay_test.dart) |
| Access controls | [Sessions](service/lib/access.dart), [quotas](service/lib/budget.dart), [provider](service/lib/provider.dart), [session prompt](lib/ui/replay_session.dart) |
| Independent setup | [Configuration](service/lib/config.dart), [launcher](service/bin/server.dart), [setup tests](service/test/launcher_test.dart) |
| Provider selection | [Settings](lib/ui/providers.dart), [connection state](lib/data/provider_settings.dart), [Android test](integration_test/providers_test.dart) |
| Live aircraft | [Feed](service/lib/aircraft.dart), [refresh](lib/data/live_flights.dart), [parser](lib/layers/flights.dart), [card](lib/ui/flight_card.dart), [markers](globe/aircraft.js), [invented aircraft](service/test/flight_server.dart) |
| Shared replay | [Two-user service tests](service/test/shared_test.dart), [Android switch](integration_test/provider_switch_test.dart), [setup and operator checks](docs/shared-service.md) |

Use the [clean checkout commands](docs/android.md#build-from-a-checkout). Run `npm ci --prefix globe --ignore-scripts` before the Android build. Rebuild the APK after changes under `globe/` and after running integration tests.

For task 13, both analyzers and 139 checks passed, covering 77 Flutter, 13 JavaScript, three Android host and 46 Dart service tests. The Android integration tests were not rerun. The [phone results](docs/feeds.md#verification-on-29-december-2026) cover live and invented aircraft.

For task 12c, both analyzers and 74 checks passed, covering 40 Flutter, ten JavaScript, three Android host and 21 Dart service tests. The [shared switch and cold restart](docs/shared-service.md#verification-on-29-december-2026), self-hosted check and both legacy replay cases passed on the Android 16 emulator. No service connections occurred after disconnect. The [Samsung test report](service/README.md#verification-on-29-december-2026) covers tasks 11–12a. Task 12c still needs a physical phone run. The regular debug APK was rebuilt and checked for test credentials and service configuration. No signed release was made.

**Open verification** remains in tasks 01, 02, 04, 05, 08 and 09. The [task 04 physical-device profile](docs/device-results.md#physical-phone-gate) is still needed for the renderer decision. The software emulator missed the proposed frame-time targets. Record phone model, GPU, OS, WebView, settings, results and date. Other open checks include offline navigation and renderer loss, source labels at large text sizes, terrain marker heights and city tile access limits. GitHub Releases remains the planned distribution channel.
