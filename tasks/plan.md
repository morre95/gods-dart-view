# Gods Dart View for Android

**Draft for review · 29 December 2026** · [Implementation checklist](todo.md) · [Source checks and provider constraints](sources.md)

Build a Flutter app that lets someone explore Earth, switch data layers on and off, follow a moving object and ask about what they see. The scope comes from the features discussed in this conversation and [God’s Eye View at the revision inspected](https://github.com/bilawalsidhu/gods-eye-view/tree/0a679cf4c6eace03f1228ca9d0f56745d435a7ab). The Android app has yet to be built. The repository has an MIT license, a README and development skills, with no Flutter project or running backend.

## First working version

Open the app on a phone, spin the globe, turn on **Earthquakes** and tap a recent event. The Flutter detail sheet should show the same event as the accessible list, with its magnitude, depth, time, source and last refresh. Disconnect the phone. The globe stays usable and the sheet shows the age of the last good data. Reconnect and verify that the layer refreshes once.

Start with a bundled [Natural Earth map](https://www.naturalearthdata.com/about/terms-of-use/) and the [USGS daily earthquake feed](https://earthquake.usgs.gov/earthquakes/feed/v1.0/geojson.php). This tests the main interaction without an account. Test one moving object from a fixed recording next. Keep live provider work independent of the renderer experiment.

## Proposed design

| Component | Responsibility |
| --- | --- |
| Flutter and Dart | Own layer switches, data freshness, selection, the searchable list, detail sheets, accessibility, preferences and question history for the current session. |
| Android host | Embed one WebView as a Flutter platform view. Load the packaged globe from a fixed local HTTPS origin. Handle pause, resume, renderer loss and message checks. |
| CesiumJS globe | Draw terrain, imagery, points, paths and effects. Animate between valid samples. Report picks, camera bounds and capability failures. |
| Provider service | Use fixed upstream destinations, protect private credentials, share refreshes and enforce access limits. Send small, timestamped results to the phone. Allow direct reads of approved public feeds such as USGS. |

**Why try this first?** The reference already uses CesiumJS for Earth and camera tracking. Keeping that work in a small bundled scene lets Flutter own the mobile experience. The extra cost is a JavaScript build and an Android bridge. Flutter documents [performance tradeoffs for embedded Android views](https://docs.flutter.dev/platform-integration/android/platform-views). Smooth rendering on any particular phone remains unverified.

**Decision after task 04.** Measure the Flutter UI and the globe separately on the slowest target phone. Try reduced resolution and fewer labels if needed. If touch, rendering, protected messaging or resume still fails, pause more renderer work. Test an Android native globe behind the same interface against the same sample. Choose it only after confirming picking, terrain, overlays and both filter modes. A list remains useful during failure, but a list alone cannot pass the globe milestone.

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
| 01–07 | Touchable 3D globe, accessible event list, live earthquakes and recovery | Android phone and renderer test |
| 08–10 | Detailed maps where licensed, plus a replayable moving target | First globe passes measurement |
| 11–15 | Protected provider service, civil and publicly reported military flights, wider coverage | Feed terms, authentication, rate budget |
| 16–18 | Ships and shared history trails | Regional feed first, separate worldwide agreement |
| 19–21 | Calculated satellites, category controls and orbit paths | Current orbital elements and verified propagation |
| 22–24 | Transit, rail and clearly simulated road traffic | Approved regional feeds and road geometry |
| 25–27 | Camera markers, dated snapshots and live streams | Permission for each media type |
| 28–34 | Clouds, radar, lightning, playback, wind and storms | Product coverage, times and tile budgets |
| 35–36 | Wildfire detections and incident boundaries | NASA key and perimeter source |
| 37–39 | Instrument display, night vision and thermal looks | GPU budget and accurate touch picking |
| 40–42 | Grounded text and voice questions | Layer queries, consent and AI budget |
| 43–45 | Tested Android release candidate and coverage report | All enabled features verified on target hardware |

After the globe and snapshot contract work, map detail, effects and public feeds can proceed independently. After the service contract works, ship, satellite, weather, camera and transit adapters can proceed independently. Coordinate changes to the bridge, shared clock and object IDs. Give each new provider its own fixture, failure test, attribution and disable switch.

## Release risks and open questions

| Decision still open | Proposal and consequence |
| --- | --- |
| Personal app or public distribution? | Start with a private Android pilot. Public release adds provider redistribution checks, per-user service controls, a privacy notice and store preparation. Preserve applicable source notices either way. |
| Which devices should it support? | Test the oldest intended phone and a newer one. Record Android and WebView versions, startup, frame times, memory, heat and data use. Set the supported range from those results. |
| Which regions and budget? | Start globally for earthquakes, use a regional pilot for moving objects and cameras, and require explicit coverage and cost checks before adding worldwide providers. Finland is one documented example. |
| Which AI and hosting providers? | Keep provider choices open. Start with deterministic typed queries. Add one budget-limited AI service and opt-in voice after checking retention, cost and availability. |

[AISStream ends on 31 December 2026](https://aisstream.io/). [OpenSky requires a written agreement for operational use](https://opensky-network.org/about/terms-of-use). No worldwide vessel feed, global aircraft rights, paid imagery, video grant or AI budget has been confirmed. A missing grant must remain visible in the coverage report. The pilot can pass independently of full feature coverage.

## How to judge completion

The first milestone passes when a real Android phone completes the earthquake flow, survives a renderer restart and shows accurate source status. The complete feature set passes when every requested layer has a verified source for its stated coverage, each filter and voice path works on supported devices, and the [release checks](todo.md#release-checks) pass. Keep failed or unavailable items unchecked. No implementation, device benchmark, live-feed integration, deployment or purchase took place during planning.
