# Gods Dart View for Android

**Android maps and motion prototype · 29 December 2026** · [Implementation checklist](todo.md) · [Source checks and provider constraints](sources.md)

**Audience decided.** Gods Dart View will be a public, open-source Flutter app for modern Android phones. Anyone with a supported phone should be able to install it, build it from source and configure their own data providers. The app will let people explore Earth, follow moving objects and ask about the layers they see.

The feature scope comes from the project discussion and [God’s Eye View at the revision inspected](https://github.com/bilawalsidhu/gods-eye-view/tree/0a679cf4c6eace03f1228ca9d0f56745d435a7ab). The [MIT-licensed](../LICENSE) Flutter prototype now runs on Android. See the [build guide](../docs/android.md) and [emulator results](../docs/device-results.md). The [maps and motion prototype](../docs/maps-and-motion.md) adds opt-in imagery and terrain, an offline Helsinki preview and simulated flight tracking. The physical phone checks and renderer decision are still open. No backend has been added.

## First working version

Open the app on a phone, spin the globe, turn on **Earthquakes** and tap a recent event. The Flutter detail sheet should show the same event as the accessible list, with its magnitude, depth, time, source and last refresh. Disconnect the phone. The globe stays usable and the sheet shows the age of the last good data. Reconnect and verify that the layer refreshes once.

Start with a bundled [Natural Earth map](https://www.naturalearthdata.com/about/terms-of-use/) and the [USGS daily earthquake feed](https://earthquake.usgs.gov/earthquakes/feed/v1.0/geojson.php). This tests the main interaction without an account. Test one moving object from a fixed recording next. Keep live provider work independent of the renderer experiment.

## Target phones

**Priority decided.** Optimize for high visual quality and responsive interaction on modern Android phones. The first release should keep terrain detailed, labels readable and camera motion smooth while following objects. Check that taps stay accurate with weather overlays, night vision and thermal effects enabled.

Use one high-quality graphics configuration as the proposed baseline. Keep accessibility options such as reduced motion independent of graphics quality. Automatic quality scaling and a separate mode for older phones are outside the initial plan.

Test on two modern phones with different GPUs where available. Record the device models, Android and WebView versions, screen resolution and measured results. Set the minimum supported Android version and graphics requirements after checking dependencies and testing on physical phones. List untested devices separately from confirmed failures.

## Distribution

**GitHub Releases is the sole distribution channel for the first release.** Users will download a signed Android APK from [this repository’s releases](https://github.com/morre95/gods-dart-view/releases). Each release will link to the matching source tag and include installation and update instructions, tested devices, changes, known limitations and any provider setup needed.

Test a clean install for the first release. For subsequent releases, also install the new APK over the previous public version and verify that settings and provider choices survive. Users will check GitHub Releases for updates.

## Hybrid backend

**Architecture decided.** The app reads eligible public feeds directly. For advanced features, users can connect their own service or opt into a shared service. Both services support the same app and provider interface. The core app works without signing in.

### Proposed setup for a public installation

| What the user wants | Setup | What happens without it |
| --- | --- | --- |
| Explore Earth and try tracking | Install the app. A bundled map and labelled sample track work offline. | No account, key or server is needed. |
| View recent earthquakes | Enable the public USGS feed with internet access. | Keep the globe usable and show the age of any cached events. |
| Self-host advanced features | Run the open-source service, configure provider keys there and connect to its HTTPS address in **Settings → Data providers**. | Show setup instructions for affected layers. Direct feeds remain available. |
| Use a shared service | Review its operator, data handling, coverage, quotas and possible charges. Opt in for the desired layers. The operator manages provider credentials. | Keep those layers off until connected. Local queries still work. |

**Proposed routing rule.** Show the active source for each layer. If a self-hosted flight feed fails, mark that layer stale or unavailable. Never redirect queries, credentials or position data to a different operator without the user choosing it. Keep direct earthquake updates running. Isolate sessions and cached data by service and user.

**Shared service rollout.** Test both service modes with the same sample feed. Before offering a live shared instance, confirm its operator, hosting budget, provider permissions, usage limits and privacy notice. Supporting a shared service does not commit the project to funding one.

## Proposed design

| Component | Responsibility |
| --- | --- |
| Flutter and Dart | Own layer switches, data freshness, selection, the searchable list, detail sheets, accessibility, preferences and question history for the current session. |
| Android host | Embed one WebView as a Flutter platform view. Load the packaged globe from a fixed local HTTPS origin. Handle pause, resume, renderer loss and message checks. |
| CesiumJS globe | Draw terrain, imagery, points, paths and effects. Animate between valid samples. Report picks, camera bounds and capability failures. |
| Open-source provider service, self-hosted or shared | Protect private credentials and enforce access limits on approved upstream destinations. Send timestamped results to the phone. Share refreshes only for identical public requests with matching access rights. |

**Why try this first?** The reference already uses CesiumJS for Earth and camera tracking. Keeping that work in a small bundled scene lets Flutter own the mobile experience. The extra cost is a JavaScript build and an Android bridge. Flutter documents [performance tradeoffs for embedded Android views](https://docs.flutter.dev/platform-integration/android/platform-views). Smooth rendering on any particular phone remains unverified.

**Decision after task 04.** Measure the Flutter UI and the globe separately at the intended graphics quality. If performance falls short, identify the bottleneck and repeat the same test after optimization. If rendering, input, protected messaging or resume still fails, compare a native Android globe behind the same interface using the same sample and quality targets. Check picking, terrain, overlays and both filter modes before switching renderers.

### How a tap works

1. Dart requests one layer for the visible area. The source returns a snapshot with a revision, coverage, observation time, fetch time, source, attribution and status.
2. Dart validates the data and sends a batch of additions, changes and removals to the globe. Each item has a stable, source-qualified ID. Keep large image tiles and video outside this message channel.
3. The user taps a marker. The renderer returns the ID and revision. Flutter checks that both are current and opens the same record used by the list. Selecting **Follow** locks the camera until the user cancels or the track expires.
4. A late response cannot overwrite a newer revision. A hidden layer stops updating and clears its selection. On renderer restart, Flutter waits for a new ready signal, then replays current state once.

Use longitude and latitude in degrees, altitude in metres with a declared reference, earthquake depth in kilometres, and UTC times. Preserve missing values. Cap records by viewport, split queries at the date line, and disclose truncation. Never turn a failed request into an empty successful result.

**Trust boundary.** Only the bundled page may use the bridge. Validate the main frame, exact origin, schema, sizes and session ID. Keep untrusted media and provider pages out of that view. No arbitrary script or URL commands. Use [Android local assets](https://developer.android.com/develop/ui/views/layout/webapps/load-local-content) and [origin-restricted messaging](https://developer.android.com/develop/ui/views/layout/webapps/native-api-access-jsbridge). Test feature availability before use. Keep provider secrets off the phone. The upstream development server is unsuitable for public exposure.

### What the user can trust

- Show **Observed**, **Calculated**, **Forecast**, **Scheduled** or **Simulated** beside the data. Track **Stale**, **Partial**, **Unavailable** and **Outside coverage** separately. Display receipt time explicitly when observation time is missing.
- Aircraft, vessels and transit show available reports. A smoothed path between reports is an interpolation. Satellites use calculated positions. Simulated cars never identify real vehicles. Weather imagery, road camera stills and streaming video each show their own timestamps.
- Thermal and night vision are visual effects. Keep weather infrared imagery separately labelled. Fire detections and surveyed fire boundaries are separate layers. The app is for exploration and cannot certify safe routes or emergency conditions.
- Answer questions from a frozen view of the same records the user can inspect. For “How many planes are in this view?”, compute the count in code, return the area, time, partial coverage and matching IDs, then let the assistant phrase the result. If the feed failed, explain that the count is unknown. A hidden layer is different from zero results.

## Task order

Use [the checklist](todo.md) for individual dependencies, files, tests and checkpoints. These are proposed milestones. An unavailable provider blocks its own live acceptance test, while work with labelled sample data and unrelated layers can continue.

| Tasks | Working result | Key prerequisite |
| --- | --- | --- |
| 01–07 | Touchable 3D globe, accessible event list, live earthquakes and recovery | Renderer test on a modern Android phone at the intended quality |
| 08–10 | Detailed maps where licensed, plus a replayable moving target | First globe passes measurement |
| 11–12c | Self-hosted and shared connections, direct feed independence, switching and disconnect | Common service interface, documented setup and protected sessions |
| 13–15 | Civil and publicly reported military flights, wider coverage | Feed terms, authentication, rate budget |
| 16–18 | Ships and shared history trails | Regional feed first, separate worldwide agreement |
| 19–21 | Calculated satellites, category controls and orbit paths | Current orbital elements and verified propagation |
| 22–24 | Transit, rail and clearly simulated road traffic | Approved regional feeds and road geometry |
| 25–27 | Camera markers, dated snapshots and live streams | Permission for each media type |
| 28–34 | Clouds, radar, lightning, playback, wind and storms | Product coverage, times and tile budgets |
| 35–36 | Wildfire detections and incident boundaries | NASA key and perimeter source |
| 37–39 | Instrument display, night vision and thermal looks | GPU budget and accurate touch picking |
| 40–42 | Grounded text and voice questions | Layer queries, consent and AI budget |
| 43–45 | Signed APK, matching source tag, GitHub release notes and coverage report | All enabled features verified on target hardware |

After the globe and snapshot contract work, map detail, effects and public feeds can proceed independently. After the service contract works, ship, satellite, weather, camera and transit adapters can proceed independently. Coordinate changes to the bridge, shared clock and object IDs. Give each new provider its own fixture, failure test, attribution and disable switch.

## Release risks and open questions

| Decision still open | Proposal and consequence |
| --- | --- |
| When should a shared instance go live? | Test shared mode from the start. Offer a public instance once an operator, budget and feed permissions are confirmed. |
| Which regions and budget? | Start globally for earthquakes, use a regional pilot for moving objects and cameras, and require explicit coverage and cost checks before adding worldwide providers. Finland is one documented example. |
| Which AI providers? | Start with deterministic typed queries. Add one configurable AI service and opt-in voice after checking retention, cost and availability. |

[AISStream ends on 31 December 2026](https://aisstream.io/). [OpenSky requires a written agreement for operational use](https://opensky-network.org/about/terms-of-use). No worldwide vessel feed, global aircraft rights, paid imagery, video grant or AI budget has been confirmed. List the exact coverage and prerequisites in each public release. A release of the core app can pass independently of full feature coverage.

## How to judge completion

The first milestone passes when a real Android phone completes the earthquake flow, survives a renderer restart and shows accurate source status. A public release also needs a clean build without maintainer credentials, installation instructions, a provider setup guide for enabled integrations, source credits and a privacy notice. A fresh install must work with the optional service disconnected.

The complete feature set passes when every requested layer has a verified source for its stated coverage, each filter and voice path works on supported devices, and the [release checks](todo.md#release-checks) pass. Keep failed or unavailable items unchecked. No implementation, device benchmark, live-feed integration, deployment or purchase took place during planning.
