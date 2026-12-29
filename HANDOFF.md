# Gods Dart View handoff

**29 December 2026** · Android prototype `0.1.0+1` · [Plan](tasks/plan.md) · [Checklist](tasks/todo.md) · [Build guide](docs/android.md)

[PR #1](https://github.com/morre95/gods-dart-view/pull/1) and [PR #2](https://github.com/morre95/gods-dart-view/pull/2) are merged. Tasks 11–12a are on `main`. Task 12b is on `feature/provider-settings`, based on `99e7e1c`. **Next is the [task 12b physical phone check](tasks/todo.md#12b-connect-a-provider-from-settings)**, followed by task 12c.

## What works

- The bundled Natural Earth globe works offline. Earthquakes come directly from USGS. The event list, marker selection, freshness labels and last good snapshot work independently of the optional map layers.
- Tap **Map layers** in the top bar, immediately left of the crosshair. Enable **3D terrain** and **Satellite imagery** online, wait for **On**, then tap **Visit the Alps**. If a layer reports **Unavailable**, retry its switch after reconnecting.
- For offline buildings, turn on **Helsinki in 3D**. The licensed sample covers a few blocks around Senate Square. Starting the flight closes the city view. Keep the [city data notice](globe/helsinki/NOTICE.md) with the assets.
- **Flight replay** follows a simulated Pacific crossing for 40 seconds. Tap the aircraft for details, drag to release the camera, and use the tracking button to follow again. The user confirmed the earthquake switch and simulated tracking work as expected. Live aircraft positions are still future work.
- **Settings → Data providers** lets you [test a connection](docs/providers.md) and enable GDV 02. Use trusted HTTPS for remote services. In a normal debug build, the self-hosted mode also accepts the USB loopback sample. Editing the destination drops the entered code. Disconnecting cancels the request and removes the service flight. The app keeps the session in memory only.
- **Play local replay** appears in a debug build with `--dart-define=GDV_LOCAL_REPLAY=true`. The [service guide](service/README.md) covers temporary session codes, startup, quotas, the v1 contract and Android port forwarding. GDV 02 uses the local service. GDV 01 remains bundled. The normal launcher and integration test use different session setups.
- The [example configuration](service/.env.example) contains blank secret fields. Start the regular service with `dart run bin/server.dart --env-file .env` from `service/`. The optional keyed demo is simulated. For a second instance, match `GDV_PORT`, the debug client's `GDV_REPLAY_PORT` and both USB ports.

See [screenshots and layer behavior](docs/maps-and-motion.md) and [provider research](tasks/sources.md).

## Where to start next

1. Repeat the [provider integration check](docs/providers.md#reproduce-the-android-test) on an unlocked test phone. Use a separate package ID if a personal installation is present. Verify the GDV 02 label and positions, disconnect, cold-launch and check for zero additional service connections. The Samsung was locked during the task 12b attempt. Its isolated package and port forwarding were removed.
2. Read [task 12c](tasks/todo.md#12c-verify-a-shared-service-with-two-users). The current launcher supports one 15-minute local session. Start with a failing test for two users with independent permissions and quotas. Keep the fixture on loopback and require explicit selection of a shared service.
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
| Independent setup | [Configuration](service/lib/config.dart), [launcher](service/bin/server.dart), [setup tests](service/test/launcher_test.dart) |
| Provider selection | [Settings](lib/ui/providers.dart), [connection state](lib/data/provider_settings.dart), [Android test](integration_test/providers_test.dart) |

Use the [clean checkout commands](docs/android.md#build-from-a-checkout). Run `npm ci --prefix globe --ignore-scripts` before the Android build. Rebuild the APK after changes under `globe/` and after running integration tests.

Both analyzers and 70 checks passed on the task 12b branch, covering 38 Flutter, ten JavaScript, three Android host and 19 Dart service tests. The [provider check and cold restart](docs/providers.md#verification-on-29-december-2026) and both legacy replay integration cases passed on the Android 16 emulator. The [earlier Samsung checks](service/README.md#verification-on-29-december-2026) cover tasks 11–12a. The regular debug APK was rebuilt. No signed release was made.

**Open verification** includes [task 04 physical-device profiling](docs/device-results.md#physical-phone-gate), TalkBack, touch gestures, marker heights on steep slopes and real renderer loss. The software emulator missed the proposed frame-time targets. Record phone model, GPU, OS, WebView, results and date before making a renderer decision. GitHub Releases remains the planned distribution channel.
