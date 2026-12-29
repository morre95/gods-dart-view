# Android globe checks

**29 December 2026 · Development build 0.1.0+1** · [Build guide](android.md) · [Task checklist](../tasks/todo.md)

The emulator demonstrated a working offline globe, live USGS data and recovery. Hardware performance and physical touch accessibility remain open. No signed release was made.

<img src="images/globe.png" alt="The globe with daily earthquake markers over North America and a USGS status card" width="270"> <img src="images/event.png" alt="The selected Alaska earthquake with magnitude, depth, time, coordinates, ID and fetch time" width="270">

## Verification log

The test device was a disposable Android 16 API 36 x86_64 emulator, 810 × 1818 pixels at 315 dpi, WebView 133.0.6943.137 and SwiftShader software graphics. Tests used a debug APK. The regular app screenshots above were captured during two checks, so the feed time can differ.

| Task | Result |
| --- | --- |
| 01 | A fresh export of tracked code at `3e2dfb8` built with the commands in the build guide, using local SDK caches and no provider credentials. The README, license and existing skills were unchanged. |
| 02 | Launched in airplane mode, saw the Natural Earth tiles and dragged the globe. Resource diagnostics showed local workers and JPEG tiles. A blocked script during development produced a readable retry screen. The final package uses the engine bundle with dynamic JavaScript evaluation disabled. Two Android host tests check local asset routing, origin, frame and size rules. |
| 03 | Tapped the Baja California sample while offline. The list and marker share one detail sheet. Flutter tests cover duplicate taps, unknown IDs, invalid sessions, obsolete revisions and malformed messages. A Node test covers the selection of overlapping points. |
| 04 | The device test flew the two routes below, injected a renderer failure message at the Flutter channel and saw a replacement globe become ready. This tests the recovery path from the message onward. A real WebView process failure remains untested. |
| 05 | The source sheet shows observation type, coverage, age, publication and download times. Widget tests distinguish unavailable data, a valid empty result and simulated data, including switching sources with 200% text. |
| 06 | The running app showed 202 USGS reports during the first check. The [Alaska event](https://earthquake.usgs.gov/earthquakes/eventpage/aka2026zsrpyg) matched the downloaded daily GeoJSON. The ID was `aka2026zsrpyg`, M1.3, depth 5 km, latitude 61.17°, longitude −147.205°, 00:50:59 UTC. The list search, **Show on globe**, and a tap in the cluster returned the same ID after correcting overlap handling. Reports can subsequently change. |
| 07 | Enabled airplane mode and restarted the app. It restored the Alaska camera and selection, with cached data labelled stale. After reconnecting and refreshing, the label cleared and 203 events appeared. Also checked background/resume, landscape and portrait rotation, and the layer switch. Tests with controlled replies cover late results, backoff, cache expiry, corrupt files and paused request counts. |

A clean run passed 13 Flutter tests, two JVM tests and one Node test. The additional Android integration test passed on the emulator. No physical Android device was available.

## Renderer experiment

Run the following command after the [initial build](android.md). Use a real phone and profile mode for acceptance. Omit `--profile` for the emulator smoke check.

```sh
flutter test integration_test/globe_test.dart --profile -d DEVICE_ID
```

The test holds a single globe open at native resolution. It uses hybrid composition, a local ellipsoid with three tile levels, FXAA, one MSAA sample, no HDR and no sky box. It starts at the home view, then flies to longitude −64°, latitude 40° and height 6,000 km over three seconds. A Flutter progress indicator runs during both flights to collect Flutter frames. The second flight uses 1,000 deterministic markers. The log prints a JSON report for each run. Cesium intervals are measured between rendered frames. Flutter build and raster timings are captured separately.

| Markers | Globe intervals | Globe p95 | Intervals over 50 ms | Flutter frames | Build p95 | Raster p95 |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 1 | 21 | 208.8 ms | 19 | 50 | 7.1 ms | 18.4 ms |
| 1,000 | 22 | 243.6 ms | 17 | 50 | 3.6 ms | 17.8 ms |

Time from the test widget starting to the first ready signal was 8.06 seconds. A separate foreground sample from `adb shell dumpsys meminfo io.github.morre95.gods_dart_view` showed 354,083 KB PSS for the debug app process. This excludes separate renderer processes. The software renderer was slow. The two flights have too few frames to infer an effect from marker count.

### Physical phone gate

Proposed reference phone for the first profile run is a Pixel 9a. Record the actual device, GPU, resolution, Android and WebView builds. Use a second GPU family before release. These proposed targets are engineering goals pending device review.

- Measure five cold launches and five flights per scene. Target first ready within four seconds on the median launch, globe p95 at most 33 ms and Flutter build and raster p95 each at most 16.7 ms.
- Measure combined app and renderer PSS, aiming below 512 MiB with no sustained growth over ten reopens. Take screenshots with the same camera. Check labels and touch alignment after rotation.
- Check 20 marker taps, a pinch, multi-touch rotation, tilt, background/resume, renderer process loss and recovery. Require zero lost or duplicate selections and no blank resumes. Verify the list and details with TalkBack, large text and reduced motion.
- Check platform WebView traffic in sample mode to confirm zero external requests. Disable Earthquakes and confirm polling stops on the device. Run a fresh live comparison before relying on these results.

Keep the renderer decision open until these checks pass. The [maps and motion report](maps-and-motion.md) covers the subsequent optional layers and replay. Real-device profiling remains pending.
