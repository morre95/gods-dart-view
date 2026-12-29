# Gods Dart View handoff

**29 December 2026** · Android prototype `0.1.0+1` · [Plan](tasks/plan.md) · [Checklist](tasks/todo.md) · [Build guide](docs/android.md)

**Next is [task 12c, verify a shared service with two users](tasks/todo.md#12c-verify-a-shared-service-with-two-users).** Start from `main`. Tasks 11–12b are merged through [PR #1](https://github.com/morre95/gods-dart-view/pull/1), [PR #2](https://github.com/morre95/gods-dart-view/pull/2) and [PR #3](https://github.com/morre95/gods-dart-view/pull/3). The checklist now marks the phone checks for tasks 03, 06, 07, 10 and 12b complete.

## What works

- The bundled Natural Earth globe works offline. Earthquakes come directly from USGS. The event list, marker selection, freshness labels and last good snapshot work independently of the optional map layers.
- Tap **Map layers** in the top bar, immediately left of the crosshair. Enable **3D terrain** and **Satellite imagery** online, wait for **On**, then tap **Visit the Alps**. If a layer reports **Unavailable**, retry its switch after reconnecting.
- For offline buildings, turn on **Helsinki in 3D**. The licensed sample covers a few blocks around Senate Square. Starting the flight closes the city view. Keep the [city data notice](globe/helsinki/NOTICE.md) with the assets.
- **Flight replay** follows a simulated Pacific crossing for 40 seconds. Tap the aircraft for details, drag to release the camera, and use the tracking button to follow again. The user confirmed the earthquake switch and simulated tracking work as expected. Live aircraft positions are still future work.
- **Settings → Data providers** lets you [test a connection](docs/providers.md) and enable GDV 02. Use trusted HTTPS for remote services. In a normal debug build, the self-hosted mode also accepts the USB loopback sample. Editing the destination drops the entered code. Disconnecting cancels the request and removes the service flight. The app keeps the session in memory only.
- **Play local replay** appears in a debug build with `--dart-define=GDV_LOCAL_REPLAY=true`. The [service guide](service/README.md) covers temporary session codes, startup, quotas, the v1 contract and Android port forwarding. GDV 02 uses the local service. GDV 01 remains bundled. The normal launcher and integration test use different session setups.
- The [example configuration](service/.env.example) contains blank secret fields. Start the regular service with `dart run bin/server.dart --env-file .env` from `service/`. The optional keyed demo is simulated. For another self-hosted instance, match `GDV_PORT`, the USB mapping and the address in Settings. Only the separate **Play local replay** prompt uses the build-time `GDV_REPLAY_PORT`.

See [screenshots and layer behavior](docs/maps-and-motion.md) and [provider research](tasks/sources.md).

## Task 12c · Shared service

1. Start with a failing two-user service test. The [launcher](service/bin/server.dart) creates one 15-minute session. The [server](service/lib/snapshots.dart) already accepts multiple sessions, and the [budget](service/lib/budget.dart) counts requests per user and provider reads across users. Test different permissions, private results, one user exhausting their quota and the operator cap.
2. Run a second instance with the same GDV 02 fixture. Keep the development listener on loopback. Shared mode requires a trusted HTTPS endpoint, even in debug builds. Only self-hosted debug connections accept plain HTTP on `127.0.0.1`. Verify that the first request to the shared operator occurs when the user taps **Test connection** for that destination.
3. Use one APK to switch from self-hosted to shared while direct USGS updates continue. Check the displayed source and request destinations. Simulate an outage and a late reply. Neither a quota error nor an outage may reroute a request. Disconnect and cold-launch to confirm the session and flight are gone and no new service request occurs.
4. Document the operator, privacy, permissions, quotas and cost controls required before live access. Keep private credentials on the service. No live upstream, paid provider or shared hosting budget has been approved.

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

For task 12b, both analyzers and 70 checks passed, covering 38 Flutter, ten JavaScript, three Android host and 19 Dart service tests. The [provider check and cold restart](docs/providers.md#verification-on-29-december-2026) and both legacy replay integration cases passed on the Android 16 emulator. The relay counted two connections, one to test and one to play, with none after disconnect. The [Samsung test report](service/README.md#verification-on-29-december-2026) covers tasks 11–12a. The regular debug APK was rebuilt. No signed release was made.

**Open verification** remains in tasks 01, 02, 04, 05, 08 and 09. The [task 04 physical-device profile](docs/device-results.md#physical-phone-gate) is still needed for the renderer decision. The software emulator missed the proposed frame-time targets. Record phone model, GPU, OS, WebView, settings, results and date. Other open checks include offline navigation and renderer loss, source labels at large text sizes, terrain marker heights and city tile access limits. GitHub Releases remains the planned distribution channel.
