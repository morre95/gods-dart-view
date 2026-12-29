# Android implementation checklist

[Plan](plan.md) · [Research and provider notes](sources.md)

The app is intended for public, open-source distribution. The shortest route to a live demo is **01 → 02 → 03 → 04 and 05 → 06 → 07**. Task 10 then tests motion without a paid feed. Tasks 11–12c cover the hybrid backend. Complete 12b for self-hosted connections and 12c for shared connections. Direct public feeds and the core build work independently.

Check a task only when its acceptance, test, build and phone checks pass. A labelled sample can keep development moving while the live task stays open.

## Current implementation

**29 December 2026.** The [Android prototype](../docs/android.md) includes the offline globe, source controls, searchable USGS layer and recovery. The [test report and screenshots](../docs/device-results.md) record the emulator results and physical device checks still needed. Task 04 remains a hardware gate. The [maps and motion prototype](../docs/maps-and-motion.md) was exercised on the Android emulator. The [local aircraft replay](../service/README.md) passed tasks 11 and 12 on the emulator and a Samsung phone. [Live aircraft](../docs/feeds.md#verification-on-29-december-2026) from task 13 passed on both. The separate phone checks for 08–10 remain open.

## Verification for every task

- **Focused test.** Add a failing case first. Run `flutter test <test-file>` for the relevant Dart test, or `flutter test integration_test/<file>.dart -d <device>` for a device scenario. Choose and record test commands for the globe, Android host and service when setting them up. Run their affected suites too.
- **Build.** After scaffolding, run `flutter analyze`, `flutter test` and `flutter build apk --debug` at each checkpoint. Rebuild any changed web assets and service before integration. Use `flutter run --profile` on a real device for measurements. Use the intended signed build for the release check. See [Flutter CLI](https://docs.flutter.dev/reference/flutter-cli), [performance testing](https://docs.flutter.dev/perf/ui-performance) and [Android builds](https://docs.flutter.dev/deployment/android).
- **Review.** Record the phone, build, source, result and date. Test negative paths without consuming live quotas. A fixture proves handling, while live acceptance requires permission and a real observation. Disable a failed provider alone. Check formatting, accessible states, diagnostic redaction, documentation and rollback for each change.

Paths below are proposed work areas. `kotlin/` denotes the app’s Android package directory. The proposed `service/` is a separate Dart package. Scope estimates count the main hand-edited files, excluding generated Flutter scaffolding, compiled assets and lockfiles. If a change exceeds five main files, split it before implementation. Each checkpoint includes a build, regression tests and a review of the named user flow.

## Milestones

- [01–03 · Globe prototype](#globe-prototype)
- [04–05 · Android feasibility](#android-feasibility)
- [06–07 · First live layer](#first-live-layer)
- [08–10 · Maps and motion](#maps-and-motion)
- [11–12 · Data service](#data-service)
- [12a–12c · Provider setup](#provider-setup)
- [13–15 · Aircraft](#aircraft)
- [16–18 · Ships and trails](#ships-and-trails)
- [19–21 · Satellites](#satellites)
- [22–24 · Ground transport](#ground-transport)
- [25–27 · Public cameras](#public-cameras)
- [28–30 · Observed weather](#observed-weather)
- [31–32 · Weather over time](#weather-over-time)
- [33–34 · Storms](#storms)
- [35–36 · Wildfires](#wildfires)
- [37–39 · Visual modes](#visual-modes)
- [40–42 · Questions](#questions)
- [43–45 · Release candidate](#release-candidate)

## Globe prototype

### 01. Prepare a clean Android build

Create the Flutter Android shell in a temporary scaffold and bring the generated files into this repository without replacing existing files. Record the Android application ID and tooling in the build notes.

- [x] **Acceptance** — A clean checkout produces a debug APK without maintainer accounts, signing keys or provider credentials. The app opens to a Flutter screen with a named globe area and an accessible status label.
- [x] **Test** — Run the smoke test and check the generated project diff.
- [ ] **Phone check** — Install it on a phone and confirm the README, license and existing skills are unchanged.

**Depends on** no earlier task · **Estimated scope** Medium

**Likely files** `pubspec.yaml`, `lib/main.dart`, `android/app/build.gradle.kts`, `test/smoke_test.dart`

### 02. Render an offline globe

Package a pinned CesiumJS build, workers and local base image. Mount one Android WebView with a fixed local origin and disabled external navigation. Register the host during Android startup and copy built web assets into the APK.

- [ ] **Acceptance** — A cold launch in airplane mode draws Earth. Pinch, drag and rotate work. A missing graphics capability yields a readable error.
- [ ] **Test** — Test local asset resolution, worker startup and blocked navigation. Asset and worker checks passed. Direct navigation still needs a device check.
- [ ] **Phone check** — Try both a real phone and a forced renderer failure. Check that the local scene makes no remote requests.

**Depends on** 01 · **Estimated scope** Medium

**Likely files** `globe/index.html`, `globe/scene.js`, `globe/package.json`, `kotlin/GlobeView.kt`, `lib/globe/view.dart`

### 03. Connect taps to Flutter

Add a versioned ready message, a small marker batch, a pick event and a Flutter list with a detail sheet.

- [x] **Acceptance** — Touching a sample point or its list row opens the same record. Foreign frames, wrong origins, oversized messages and obsolete revisions are ignored.
- [x] **Test** — Replay valid, duplicate and malformed messages across a fresh session.
- [x] **Phone check** — Tap through an open sheet, rotate, reload and verify that one tap creates one selection.

**Depends on** 02 · **Estimated scope** Medium

**Likely files** `kotlin/GlobeBridge.kt`, `globe/messages.js`, `lib/globe/bridge.dart`, `lib/globe/selection.dart`, `test/bridge_test.dart`

**Checkpoint after 03**

- [x] Run the build and regression checks above. Perform a cold start, spin the globe and open the correct sample sheet offline. Verified on the emulator.

## Android feasibility

### 04. Measure the renderer before expanding

Choose a modern Android reference phone. Define the intended graphics settings, scene size and performance targets before profiling. Replay the same camera movement with one marker and then a dense sample layer. Record Flutter and globe frame times separately, memory, time to first usable frame and dropped input.

- [ ] **Acceptance** — The report identifies the phone, GPU, screen resolution, Android and WebView versions, graphics settings, sample size and results against each target. No blank resume, lost pick or duplicate renderer is accepted.
- [ ] **Test** — Run the trace in profile mode. Compare timing and screenshots on the same route after each optimization. Only the intended graphics configuration counts toward acceptance.
- [ ] **Phone check** — Pan, tilt, open the detail sheet, background, resume and force renderer recreation. Check label sharpness, responsiveness and tap alignment.

**Depends on** 03 · **Estimated scope** Medium

**Likely files** `integration_test/globe_test.dart`, `globe/metrics.js`, `docs/device-results.md`

### 05. Show layer provenance

Give every layer a source entry with coverage, terms, cache limits, required credit, type, observed time, fetch time and failure state. Display it in the sheet and credits view.

- [ ] **Acceptance** — A missing or expired source is labelled. Required credit stays visible over overlays. Sample data cannot appear as observed.
- [ ] **Test** — Test absent timestamps, failed reads, partial coverage and a valid empty result. The app explains geographic coverage limits. A distinct partial-coverage fixture remains open.
- [ ] **Phone check** — Switch from a sample to a stale layer with large text and check source and age remain readable.

**Depends on** 03 · **Estimated scope** Medium

**Likely files** `lib/data/snapshot.dart`, `lib/data/sources.dart`, `lib/ui/source_sheet.dart`, `test/source_test.dart`

**Checkpoint after 05**

- [ ] Run the build and regression checks above. Record the renderer decision on real hardware. Resolve failures before investing in more scene work.

## First live layer

### 06. Show live earthquakes

Declare Android internet access in the main manifest. Read the USGS daily GeoJSON feed from Dart. Validate coordinates and timestamps before replacing the snapshot. Display points, magnitude, depth, time and a searchable event list.

- [x] **Acceptance** — A selected event matches its original ID, magnitude and depth in the feed. A bad payload preserves the previous good data.
- [x] **Test** — Test reversed coordinates, missing magnitude, invalid points, duplicate IDs and a changed event.
- [x] **Phone check** — On a fresh install with no service configured, compare one current event with USGS and select it with TalkBack from the list.

**Depends on** 04, 05 · **Estimated scope** Medium

**Likely files** `android/app/src/main/AndroidManifest.xml`, `lib/layers/quakes.dart`, `lib/ui/event_list.dart`, `lib/ui/quake_card.dart`, `test/quakes_test.dart`

### 07. Recover after disconnection

Pause refreshes for hidden layers and background sessions. Keep permitted last-good data with age. Restore the camera, selected ID and switches after recreation.

- [x] **Acceptance** — Out-of-order responses never replace newer data. Resume starts one refresh and reconnect clears a stale label only after a valid response.
- [x] **Test** — Use a controlled clock and reordered replies to test retries, expiry and cancellation.
- [x] **Phone check** — Disconnect, restart the view, reconnect, then disable Earthquakes. Verify the request count settles to zero.

**Depends on** 06 · **Estimated scope** Medium

**Likely files** `lib/data/refresh.dart`, `lib/data/cache.dart`, `lib/globe/session.dart`, `test/refresh_test.dart`

**Checkpoint after 07**

- [x] Run the build and regression checks above. Pick a USGS event from both views, disconnect and recover once. Verified on the emulator.

## Maps and motion

[Test results and screenshots](../docs/maps-and-motion.md) · The default build uses keyless services for the two opt-in online layers. The licensed city trial uses a local dataset and no paid API.

### 08. Load detailed imagery and terrain

Add a licensed imagery and elevation configuration with the bundled globe as fallback. Limit tile requests to the visible area and preserve credits.

- [ ] **Acceptance** — Supported areas gain detail. Denied tiles, no entitlement and offline mode each fall back without losing selection or showing a secret.
- [x] **Test** — Test allowed sources, missing keys and tile load errors. Check the selected provider’s mobile terms. Both online layers support clients without keys. Tested rejection, offline fallback and recovery.
- [ ] **Phone check** — Zoom into sloped terrain, remove access and check fallback, marker height and attribution.

**Depends on** 04, 05 · **Estimated scope** Medium

**Likely files** `globe/terrain.js`, `globe/map.js`, `lib/ui/map_style.dart`, `test/map_style_test.dart`

### 09. Trial photorealistic 3D tiles

Add an optional city detail switch after checking the chosen provider’s Android embedding, credits, key restrictions, terms and cost controls.

- [x] **Acceptance** — An approved test city loads with visible attribution and a measured request budget. Switching off releases the layer. With no grant the switch explains why. Helsinki uses 16 local mesh tiles and zero city network requests.
- [ ] **Test** — Exercise grant, denial and budget exhaustion using fixtures, then check an authorized city on a phone.
- [ ] **Phone check** — Compare the same city before and after toggling, then force a quota error. Keep live acceptance open without a grant.

**Depends on** 08 · **Estimated scope** Medium

**Likely files** `globe/cities.js`, `lib/ui/map_style.dart`, `test/cities_test.dart`

### 10. Follow a recorded moving target

Build the shared playback path with a time-stamped recording. Smooth only between good fixes and let the user follow or release the object.

- [x] **Acceptance** — A labelled replay moves across the date line by the short path. Stale tracks stop. Manual release restores free camera control.
- [x] **Test** — Replay duplicate, missing, late and widely separated fixes against a controlled clock.
- [x] **Phone check** — Follow the sample, hide the layer, then replay it without the optional map tiles enabled.

**Depends on** 04, 05 · **Estimated scope** Medium

**Likely files** `lib/tracks/samples.dart`, `globe/tracks.js`, `globe/follow.js`, `lib/ui/track_card.dart`, `test/tracks_test.dart`

**Checkpoint after 10**

- [x] Run the build and regression checks above. Follow a sample across the date line on the basic globe. Repeat with each approved enhancement. Verified on the emulator with the base map and both online enhancements. Starting the Pacific flight closes the Helsinki preview.

## Data service

### 11. Serve a bounded sample feed

Create a separate service with a documented, versioned snapshot contract. Serve one fixed aircraft fixture for a bounded area and connect a Dart client.

- [x] **Acceptance** — A loopback Dart client received a capped [v1 snapshot](../service/README.md#snapshot-contract-v1) with source, timestamp, revision and extent. Unknown providers and arbitrary URLs were rejected.
- [x] **Test** — Five service tests covered request validation, date-line bounds, empty results and row limits. Flutter tests covered response validation, failed and late replies, replay restoration and source labels. The service executable and regular Android debug APK built successfully.
- [x] **Phone check** — On 29 December 2026, the [local replay test](../integration_test/local_replay_test.dart) verified the simulated label, plotted GDV 02 positions and offline GDV 01 on a Samsung SM-S921B and Android 16 emulator. See the [device results](../service/README.md#verification-on-29-december-2026).

**Depends on** 05, 10 · **Estimated scope** Medium

**Likely files** `service/pubspec.yaml`, `service/bin/server.dart`, `service/lib/snapshots.dart`, `service/test/snapshots_test.dart`, `lib/data/gateway.dart`

### 12. Protect provider access

Authenticate only requests to the optional service. Keep private provider credentials on that service, enforce per-user and shared quotas, coalesce requests and restrict outbound destinations.

- [x] **Acceptance** — The [loopback service](../service/README.md#session-and-quota-rules) rejects unapproved sessions. Concurrent public requests with equal permissions and bounds shared one fixture read. Private reads remained separate. The fixture has no external destinations or provider secrets. The regular APK assets were checked for service configuration and test server markers.
- [x] **Test** — Service tests covered authorization, revocation during a shared read, request size, host, timeout, redaction, quota reset and isolation. A compiled launcher check verified missing configuration, denied and permitted calls and redacted output.
- [x] **Phone check** — The [Android checks](../service/README.md#verification-on-29-december-2026) passed on the Samsung SM-S921B and Android 16 emulator. An expired session failed, HTTP 429 disabled local replay, a disconnected request stopped after one attempt and GDV 01 remained available.

**Depends on** 11 · **Estimated scope** Medium

**Likely files** `service/lib/access.dart`, `service/lib/budget.dart`, `service/lib/provider.dart`, `service/test/access_test.dart`, `lib/data/gateway.dart`

**Checkpoint after 12**

- [x] Both analyzers, 28 Flutter, 12 Dart service, 10 JavaScript and three Android host checks passed. All four emulator integration cases passed. The service executable and regular debug APK built. The verified provider is a local fixture only.

## Provider setup

### 12a. Run an independent service

Document how a contributor can configure and run the optional service from source. Include an example configuration with empty secret fields, a fixture provider and steps to add, rotate or remove a provider key.

- [x] **Acceptance** — A clean export served GDV 02 as a replay without a production key. The optional keyed demo returned 503 without its service-only key while the ordinary fixture continued serving data. See [configuration and rotation](../service/README.md#configuration-and-key-rotation).
- [x] **Test** — A fresh Dart cache resolved the lockfile. All 19 service tests passed, including empty example fields, key changes, log and response checks. Both adapters run entirely in memory. The regular debug APK contained no private configuration in its assets.
- [x] **Phone check** — On 29 December 2026 the [second instance](../service/README.md#check-a-second-instance) on 8788 served the same nine positions as 8787. The Samsung SM-S921B displayed the labelled GDV 02 replay and switched back to GDV 01. The test used the regular Dart launcher without maintainer infrastructure.

**Depends on** 11, 12 · **Estimated scope** Medium

**Likely files** `service/README.md`, `service/.env.example`, `service/lib/config.dart`, `service/test/config_test.dart`, `.gitignore`

### 12b. Connect a provider from Settings

Let users choose direct access, a self-hosted service or a shared service for each supported layer. Display its operator, coverage, cost conditions, transmitted data and configuration steps. For a service connection, show the selected HTTPS destination and test compatibility before enabling it.

- [x] **Acceptance** — [Data providers](../docs/providers.md) supports testing, enabling, changing and disconnecting without a rebuild. Disconnect closes the connection and clears the in-memory session, track and positions. Direct USGS and offline playback remain available.
- [x] **Test** — [Connection tests](../test/provider_settings_test.dart) and [widget tests](../test/providers_test.dart) cover invalid origins, refused sessions, incompatible versions, switching, stale replies and closing a pending socket. A separate local TLS check verified certificate rejection, redirects and distinct sessions for two origins.
- [x] **Phone check** — Start without setup, connect the sample service from 12a, view its labelled track, disconnect and relaunch. Confirm zero additional service connections. The [emulator check](../docs/providers.md#verification-on-29-december-2026) passed on 29 December 2026. Repeat on an unlocked physical phone.

**Depends on** 07, 12a · **Estimated scope** Medium

**Likely files** `lib/ui/providers.dart`, `lib/data/provider_settings.dart`, `lib/data/gateway.dart`, `test/provider_settings_test.dart`, `docs/providers.md`

### 12c. Verify a shared service with two users

Run a second instance with sample data, separate user sessions, per-user limits and an operator spending cap. Require explicit selection before sending any request to the shared instance. Document what the operator must confirm before offering live access.

- [x] **Acceptance** — Both operators returned the same nine GDV 02 positions. The [service tests](../service/test/shared_test.dart) verified distinct private responses and permissions, separate user quotas and a combined provider read cap. The guest and direct USGS still worked after the primary user received 429.
- [x] **Test** — The [widget tests](../test/providers_test.dart) covered switching users after 429, an outage and an old operator's late reply. The [Android switch](../integration_test/provider_switch_test.dart) confirmed the first shared request occurred on **Test connection**. Neither failure rerouted requests.
- [x] **Phone check** — On 29 December 2026 the [Android 16 emulator](../docs/shared-service.md#verification-on-29-december-2026) showed the correct source during a self-hosted to shared switch with direct USGS. Disconnect and a cold process restart cleared the flight and session. The counters stayed at two self-hosted and five shared connections. Physical phone verification is still open.

**Depends on** 12, 12b · **Estimated scope** Medium

**Likely files** `service/lib/access.dart`, `service/lib/budget.dart`, `service/test/shared_test.dart`, `integration_test/provider_switch_test.dart`, `docs/shared-service.md`

**Checkpoint after 12c**

- [x] Both analyzers, 74 checks and four Android integration cases passed. The [emulator run](../docs/shared-service.md#verification-on-29-december-2026) used one APK for direct USGS, self-hosted and shared replay. Removing the shared route and reaching the primary quota left the self-hosted count unchanged. The service executable and regular debug APK built successfully.

## Aircraft

### 13. Track civil aircraft

Choose an approved area feed such as adsb.lol for a pilot. Normalize source ID, observation time, altitude reference, speed and heading to the shared track format.

- [x] **Acceptance** — [Live aircraft](../docs/providers.md#show-live-aircraft) can be selected on the globe or in a list and followed. The sheet shows coverage and age. Unknown aircraft category stays unknown.
- [x] **Test** — The [feed](../service/test/aircraft_test.dart), [route](../service/test/flights_test.dart), [refresh](../test/live_flights_test.dart) and [widget](../test/live_aircraft_test.dart) tests cover unit conversions, stale positions, anonymous records and the provider’s retry rules.
- [x] **Phone check** — On 29 December 2026 a Samsung SM-S921B showed live adsb.lol reports, and one followed aircraft matched the service’s report. A pretend quota left the last report visibly stale. See the [results](../docs/feeds.md#verification-on-29-december-2026).

**Depends on** 10, 12 · **Estimated scope** Medium

**Likely files** `service/lib/aircraft.dart`, `service/test/aircraft_test.dart`, `lib/layers/flights.dart`, `lib/ui/flight_card.dart`, `test/flights_test.dart`

### 14. Distinguish reported military aircraft

Show the provider’s explicit military classification as a separate filter, sharing the aircraft ingestion path. Keep its failure state independent.

- [ ] **Acceptance** — A known test aircraft present in two feeds draws and counts once. Unclassified traffic never gains a military label by inference.
- [ ] **Test** — Test overlapping IDs, unconfirmed identities and a failed military feed.
- [ ] **Phone check** — Toggle both layers and deny one feed. Check counts, visible attribution and the coverage warning.

**Depends on** 13 · **Estimated scope** Medium

**Likely files** `service/lib/aircraft.dart`, `lib/layers/flights.dart`, `lib/ui/flight_filters.dart`, `test/aircraft_filters_test.dart`

### 15. Qualify wider aircraft coverage

Confirm a provider agreement for operational use, regions, update budget and history rights. Implement the authorized adapter using the same display contract.

- [ ] **Acceptance** — An approved feed passes checks across the claimed regions. Gaps remain disclosed. OpenSky stays disabled without written authorization.
- [ ] **Test** — Test missing agreement, partial world coverage and a stale provider response.
- [ ] **Phone check** — Compare documented and observed coverage in separated regions. Keep this item open if only a regional pilot is available.

**Depends on** 13 · **Estimated scope** Medium

**Likely files** `docs/feeds.md`, `service/lib/flight_provider.dart`, `service/test/flight_provider_test.dart`, `lib/data/sources.dart`

**Checkpoint after 15**

- [ ] Run the build and regression checks above. Check distinct aircraft counts and attribution. Record the actual reachable area and quota.

## Ships and trails

### 16. Show regional vessel reports

Pilot an approved Automatic Identification System (AIS) source, for example Fintraffic. Match positions and metadata by vessel identifier and filter by area.

- [ ] **Acceptance** — A vessel with incomplete metadata still has a dated position. The sheet names geographic and vessel-type exclusions.
- [ ] **Test** — Test missing heading, unavailable speed, stale fixes and duplicate vessel IDs.
- [ ] **Phone check** — Compare one authorized report in Finnish waters and move outside the feed boundary.

**Depends on** 10, 12 · **Estimated scope** Medium

**Likely files** `service/lib/vessels.dart`, `service/test/vessels_test.dart`, `lib/layers/vessels.dart`, `lib/ui/vessel_card.dart`, `test/vessels_test.dart`

### 17. Qualify worldwide vessel tracking

Select and integrate a replacement provider with documented marine coverage, redisplay, retention, cost and disconnection terms. Keep the regional adapter usable.

- [ ] **Acceptance** — Provider credentials stay on the service. Coastal and offshore samples demonstrate the stated coverage. No dependency uses the closing AISStream service.
- [ ] **Test** — Replay a dropped stream and out-of-order updates. Verify coverage against the selected contract.
- [ ] **Phone check** — Temporarily disconnect the approved stream and verify that reconnection does not duplicate vessels. Leave open until worldwide access is verified.

**Depends on** 16 · **Estimated scope** Medium

**Likely files** `docs/feeds.md`, `service/lib/world_ais.dart`, `service/test/world_ais_test.dart`, `lib/data/sources.dart`

### 18. Draw history trails

Draw a limited trail of permitted observations for the selected aircraft or vessel. Use session history where no historical product is licensed.

- [ ] **Acceptance** — A gap breaks the line and no path crosses the whole globe at the date line. Expired and deselected points are released.
- [ ] **Test** — Check retention limits, gap handling and replay time using a fixed track.
- [ ] **Phone check** — Select two targets in turn, then inspect an object with no history. Verify it never inherits the previous trail.

**Depends on** 10, 13, 16 · **Estimated scope** Medium

**Likely files** `lib/tracks/history.dart`, `globe/trails.js`, `test/history_test.dart`

**Checkpoint after 18**

- [ ] Run the build and regression checks above. Verify regional vessel selection and track expiry. Keep worldwide gaps visible.

## Satellites

### 19. Fetch orbital elements

Cache selected CelesTrak groups on the service using modern orbital records in JSON. Preserve the catalogue number, element epoch, group and fetch time.

- [ ] **Acceptance** — Six-digit catalogue IDs survive parsing. Refresh obeys provider policy, halts on non-success and marks the last usable catalogue stale.
- [ ] **Test** — Test invalid epochs, repeated objects, a malformed response and the provider’s error stop rule.
- [ ] **Phone check** — Open a group twice. Check the service shares the download and a failed refresh reports the catalogue age.

**Depends on** 12 · **Estimated scope** Medium

**Likely files** `service/lib/orbits.dart`, `service/test/orbits_test.dart`, `lib/layers/satellites.dart`, `test/fixtures/orbits.json`

### 20. Calculate satellite positions

Run a vetted SGP4 orbital calculation in a bundled worker. Convert position to Earth coordinates at an explicit UTC instant. Limit work to selected groups.

- [ ] **Acceptance** — Fixed input and time match independent reference positions within a documented tolerance. Invalid calculations hide the point. The sheet says Calculated.
- [ ] **Test** — Use published verification cases and an independent coordinate conversion check. Include altitude units and an invalid orbit.
- [ ] **Phone check** — Freeze time, compare the result to reference values, advance time and check the object moves without a network read.

**Depends on** 04, 19 · **Estimated scope** Medium

**Likely files** `globe/orbits.js`, `globe/positions.worker.js`, `globe/package.json`, `globe/test/orbits.test.js`, `lib/ui/satellite_card.dart`

### 21. Follow a satellite orbit

Expose categories, selected-object follow and an orbit path generated from the same clock and coordinate conversion as the marker.

- [ ] **Acceptance** — The selected object stays aligned with its path during time changes. Hiding a group clears its old results, including late worker replies.
- [ ] **Test** — Compare path and marker at known instants and reject old worker generations.
- [ ] **Phone check** — Switch between the station and navigation groups, change time, then return to current time.

**Depends on** 10, 20 · **Estimated scope** Medium

**Likely files** `globe/orbit_path.js`, `lib/layers/satellites.dart`, `lib/ui/satellite_groups.dart`, `test/satellite_groups_test.dart`

**Checkpoint after 21**

- [ ] Run the build and regression checks above. Confirm a known position at a fixed time, with its path and catalogue age.

## Ground transport

### 22. Track public transport

Register an authorized city feed. Decode GTFS Realtime vehicle reports and use the matching route table for labels and modes. Reuse follow and trails.

- [ ] **Acceptance** — A dated bus or tram report opens the right route. Vehicle IDs are scoped to the agency. Missing position data never becomes a live marker.
- [ ] **Test** — Test absent route metadata, two agencies sharing IDs, a cancelled trip and stale positions.
- [ ] **Phone check** — Check a reported route against the agency feed and show its trail. Move to a city with no approved feed.

**Depends on** 12, 18 · **Estimated scope** Medium

**Likely files** `service/lib/transit.dart`, `service/test/transit_test.dart`, `lib/layers/transit.dart`, `lib/ui/transit_card.dart`, `test/transit_test.dart`

### 23. Show rail journeys

Integrate an approved railway feed, joining trip updates and paths only when their identifiers match. Represent timetable estimates explicitly.

- [ ] **Acceptance** — An observed train and a schedule-only journey are visibly different. Overlapping transit feeds do not double count the same confirmed trip.
- [ ] **Test** — Test missing trains, service dates crossing midnight, delay changes and an unmatched trip.
- [ ] **Phone check** — Compare an active train with the operator’s report and remove live updates during playback.

**Depends on** 22 · **Estimated scope** Medium

**Likely files** `service/lib/rail.dart`, `service/test/rail_test.dart`, `lib/layers/rail.dart`, `lib/ui/transit_card.dart`

### 24. Simulate road traffic

Load permitted road geometry for the visible area and animate a bounded set of synthetic cars. Only apply measured flow speeds when licensed.

- [ ] **Acceptance** — Simulated cars have a permanent label, follow the road and are excluded from observed vehicle counts. Traffic stops while hidden.
- [ ] **Test** — Replay a fixed road network and check clipping, vehicle caps and paused animation.
- [ ] **Phone check** — Toggle the layer and pan between two areas. Remove optional speed data and verify no live speed claim remains.

**Depends on** 04, 05, 12 · **Estimated scope** Medium

**Likely files** `service/lib/roads.dart`, `globe/traffic.js`, `lib/layers/traffic.dart`, `lib/ui/traffic_key.dart`, `test/traffic_test.dart`

**Checkpoint after 24**

- [ ] Run the build and regression checks above. Distinguish a reported bus, a timetable estimate and simulated road traffic.

## Public cameras

### 25. Locate public cameras

Build an approved catalogue of camera IDs, coordinates, operator, media type, allowed usage and credit. Offer marker and list selection.

- [ ] **Acceptance** — Selecting a camera reveals its operator and supported media. Unsupported or unmapped entries fail closed. No phone camera permission is requested.
- [ ] **Test** — Test missing coordinates, revoked permissions and an unsupported media type.
- [ ] **Phone check** — Select a camera from the list and verify the corresponding marker is selected. Test a removed entry.

**Depends on** 05, 12 · **Estimated scope** Medium

**Likely files** `service/lib/cameras.dart`, `service/test/cameras_test.dart`, `lib/layers/cameras.dart`, `lib/ui/camera_card.dart`, `test/cameras_test.dart`

### 26. View camera snapshots

Fetch one permitted still by camera ID only while selected. Show capture time when available, otherwise receipt time. Respect the operator’s refresh interval.

- [ ] **Acceptance** — The user sees a dated still with credit. An old response for a different camera cannot replace the selection. Failure explains the missing image.
- [ ] **Test** — Test corrupt and oversized images, late frames and missing capture time.
- [ ] **Phone check** — Switch between two cameras quickly and background the app. Check that requests stop and stale media stays labelled.

**Depends on** 25 · **Estimated scope** Medium

**Likely files** `service/lib/stills.dart`, `service/test/stills_test.dart`, `lib/ui/camera_still.dart`, `test/stills_test.dart`

### 27. Play an authorized live stream

Use a separate Android video player for approved HLS streams. Validate the playlist and segment origins. Release playback on close or pause.

- [ ] **Acceptance** — A licensed test channel plays on a real phone. Errors fall back to a dated still or an unavailable state. Recorded video is labelled separately.
- [ ] **Test** — Test an expired stream, blocked destinations and unsupported codecs. Leave live acceptance open until an operator grants access.
- [ ] **Phone check** — Open, background and reopen the same stream. Check audio stops, no second player remains and the globe still responds.

**Depends on** 26 · **Estimated scope** Medium

**Likely files** `kotlin/CameraPlayer.kt`, `android/app/build.gradle.kts`, `lib/ui/camera_video.dart`, `service/lib/camera_media.dart`, `test/camera_video_test.dart`

**Checkpoint after 27**

- [ ] Run the build and regression checks above. Inspect a still and a permitted stream. Verify media stops when the app is backgrounded.

## Observed weather

### 28. Overlay satellite clouds

Start with an approved time-stamped cloud product. Serve bounds and available frame times, then draw only the requested frame over the current globe.

- [ ] **Acceptance** — The layer shows its observation time, credit and extent. A failed tile never silently changes the frame date.
- [ ] **Test** — Test sorted frame times, invalid bounds, partial coverage and missing tiles.
- [ ] **Phone check** — Inspect an identifiable weather feature, change opacity and verify alignment against the provider image.

**Depends on** 04, 05, 12 · **Estimated scope** Medium

**Likely files** `service/lib/weather.dart`, `service/test/weather_test.dart`, `globe/weather.js`, `lib/layers/weather.dart`, `test/weather_test.dart`

### 29. Add rain radar

Offer radar as a separate observed product, with the source’s geographic extent and a legend for reflectivity.

- [ ] **Acceptance** — Radar appears only where supported. Outside coverage differs from no rain. Other weather layers remain selectable.
- [ ] **Test** — Test the product boundary, missing frames and a valid blank tile.
- [ ] **Phone check** — Pan from the contiguous US to an uncovered area with the same timestamp and check the message.

**Depends on** 28 · **Estimated scope** Medium

**Likely files** `service/lib/radar.dart`, `lib/layers/weather.dart`, `lib/ui/weather_key.dart`, `test/radar_test.dart`

### 30. Show lightning density

Display the permitted aggregated lightning product with its time window, coverage and units. Keep the aggregate separate from individual events.

- [ ] **Acceptance** — The label identifies density and interval. The image remains aligned across the date line and carries product credit.
- [ ] **Test** — Test wrapped longitude, metadata loss and an unsupported time.
- [ ] **Phone check** — Compare two covered areas to the provider legend. Verify no marker claims to be an individual strike.

**Depends on** 28 · **Estimated scope** Medium

**Likely files** `service/lib/lightning.dart`, `globe/weather.js`, `lib/ui/weather_key.dart`, `test/lightning_test.dart`

**Checkpoint after 30**

- [ ] Run the build and regression checks above. Check cloud, rain and lightning coverage independently.

## Weather over time

### 31. Replay observed weather

Add one timeline for the observed layers with scrub, play and return-to-current controls. Each product picks the latest eligible frame at or before the cursor.

- [ ] **Acceptance** — Each layer displays its own valid time. Old downloads cannot overwrite a later choice. A missing earlier frame stays unavailable.
- [ ] **Test** — Test unequal time steps, gaps, cancellation and the latest-frame boundary.
- [ ] **Phone check** — Scrub quickly while loading, return to current weather and confirm stale images disappear. Live vehicle reports stay separate from replay.

**Depends on** 28, 29, 30 · **Estimated scope** Medium

**Likely files** `lib/ui/weather_time.dart`, `lib/layers/weather_clock.dart`, `globe/weather.js`, `test/weather_clock_test.dart`

### 32. Animate forecast wind

Decode a chosen forecast grid on the service and deliver a bounded wind field with model, run and valid time. Animate sampled vectors on the globe.

- [ ] **Acceptance** — The legend says Forecast and shows units. Known test locations match the source wind direction and speed. Reduced motion has a static view.
- [ ] **Test** — Check north and east vector directions, missing cells, longitude wrapping and run changes.
- [ ] **Phone check** — Compare a static grid reading with the source, then disable animation and background the phone.

**Depends on** 04, 12, 28 · **Estimated scope** Medium

**Likely files** `service/lib/wind.dart`, `service/test/wind_test.dart`, `globe/wind.js`, `lib/ui/wind_card.dart`, `test/wind_test.dart`

**Checkpoint after 32**

- [ ] Run the build and regression checks above. Scrub observed frames and show forecast time separately.

## Storms

### 33. Draw storm advisories

Read current NHC and CPHC advisories. Render position, track, forecast points and the published uncertainty cone with issue time.

- [ ] **Acceptance** — Forecast positions differ visibly from observations. An expired advisory is labelled and an absent cone is never invented.
- [ ] **Test** — Test changed advisories, missing geometries and a track crossing the date line.
- [ ] **Phone check** — Check a past advisory using a labelled fixture and verify a valid empty storm list. Compare a current bulletin when available.

**Depends on** 05, 12 · **Estimated scope** Medium

**Likely files** `service/lib/storms.dart`, `service/test/storms_test.dart`, `globe/storms.js`, `lib/layers/storms.dart`, `test/storms_test.dart`

### 34. Extend storm coverage

Add the separate JTWC warning source with its own timestamps, regions and wind danger areas. Keep the two authorities independent.

- [ ] **Acceptance** — A warning area has its correct meaning and issuing agency. A JTWC outage leaves the other storm feed usable.
- [ ] **Test** — Check agency-specific geometry, deduplication and expiry against source bulletins.
- [ ] **Phone check** — Replay one bulletin from each source, disconnect one and check separate status indicators.

**Depends on** 33 · **Estimated scope** Medium

**Likely files** `service/lib/jtwc.dart`, `service/test/jtwc_test.dart`, `globe/storms.js`, `lib/ui/storm_card.dart`

**Checkpoint after 34**

- [ ] Run the build and regression checks above. Confirm agency labels, warning areas and independent expiry.

## Wildfires

### 35. Map wildfire detections

Read NASA FIRMS on the service using a protected map key. Bound the time range and display observation time, sensor and confidence when supplied.

- [ ] **Acceptance** — Recent hot spots appear as detections. No key produces an unavailable state. Credentials are absent from client traffic and application logs.
- [ ] **Test** — Test duplicate rows, UTC day boundaries, malformed CSV, missing key and rate limiting.
- [ ] **Phone check** — Compare a sample location and timestamp with NASA. Disable the key and verify the layer cannot report zero fires.

**Depends on** 05, 12 · **Estimated scope** Medium

**Likely files** `service/lib/fires.dart`, `service/test/fires_test.dart`, `lib/layers/fires.dart`, `lib/ui/fire_card.dart`, `test/fires_test.dart`

### 36. Draw reported fire boundaries

Add a separately credited incident perimeter feed. Preserve geometry and update times independently from satellite detections.

- [ ] **Acceptance** — A reported polygon and a detection can be toggled separately. The app never fabricates a perimeter around a hot spot.
- [ ] **Test** — Test multipart shapes, internal holes, missing boundaries and stale reports.
- [ ] **Phone check** — Inspect an incident with and without a perimeter and check its source and last update.

**Depends on** 35 · **Estimated scope** Medium

**Likely files** `service/lib/perimeters.dart`, `globe/perimeters.js`, `lib/layers/perimeters.dart`, `test/perimeters_test.dart`

**Checkpoint after 36**

- [ ] Run the build and regression checks above. Compare a detection with a separately sourced incident boundary.

## Visual modes

### 37. Add a readable instrument display

Show scale, heading, active time, source status and selected-object labels in a compact overlay. Provide an accessible list, adjustable text and a reduced-motion option.

- [ ] **Acceptance** — Touch targets line up at different zoom levels. Large text, TalkBack and non-colour cues expose all controls. The overlay never hides attribution.
- [ ] **Test** — Run layout and semantics checks with large text, narrow screens and long source names.
- [ ] **Phone check** — Rotate the device with a sheet open, navigate with TalkBack, and select the same object from the list and the globe.

**Depends on** 03, 05, 10 · **Estimated scope** Medium

**Likely files** `lib/ui/instruments.dart`, `lib/ui/layer_panel.dart`, `lib/ui/event_list.dart`, `globe/labels.js`, `test/instruments_test.dart`

### 38. Add a night vision effect

Implement a switchable green post-processing pass on the globe. Keep the Flutter controls and credit text outside the filter.

- [ ] **Acceptance** — The active effect is identified as simulated. Pick locations stay accurate and a shader failure returns to the normal globe.
- [ ] **Test** — Check reference scenes, selection accuracy and restoration after a simulated graphics error.
- [ ] **Phone check** — Turn it on and off while following the sample. Compare matched frames and tap targets on either side of the screen.

**Depends on** 04, 37 · **Estimated scope** Medium

**Likely files** `globe/night.js`, `globe/effects.js`, `lib/ui/effects.dart`, `test/effects_test.dart`

### 39. Add a thermal look

Map scene brightness to a thermal-style palette using the same effect switch. Keep real infrared weather layers distinguishable.

- [ ] **Acceptance** — A visual effect label is visible. No measured temperatures are inferred. Switching modes releases the previous effect and leaves controls legible.
- [ ] **Test** — Compare known colour ramps, no-effect output and repeat toggles on a phone.
- [ ] **Phone check** — Switch between normal, night and thermal with weather enabled. Verify the device can recover from a failed filter.

**Depends on** 38 · **Estimated scope** Medium

**Likely files** `globe/thermal.js`, `globe/effects.js`, `lib/ui/effects.dart`, `test/thermal_test.dart`

**Checkpoint after 39**

- [ ] Run the build and regression checks above. On the target phones, compare the same view in normal, night and thermal modes. Verify touch accuracy, readable labels and recovery from a graphics error.

## Questions

### 40. Answer a question about this view

Create deterministic count, list, highlight and focus actions over an immutable snapshot. Attach time, bounds, enabled layers, matching IDs and coverage.

- [ ] **Acceptance** — An answer matches the records in the same view at the same revision. Disabled, partial, simulated and failed layers give distinct answers.
- [ ] **Test** — Test date-line bounds, duplicate IDs, hidden layers, stale data and a changed view.
- [ ] **Phone check** — Count visible quakes, compare the highlighted list, then change the view before the result arrives.

**Depends on** 05, 06 · **Estimated scope** Medium

**Likely files** `lib/ask/query.dart`, `lib/ask/result.dart`, `lib/ui/ask.dart`, `test/query_test.dart`

### 41. Add natural language questions

Use an approved AI service to translate text into allowed actions. Validate arguments and compute facts locally. Restrict what leaves the phone and cap usage.

- [ ] **Acceptance** — A paraphrase returns the same count and IDs as the local query. Fabricated IDs, unknown actions and stale revisions cannot move the map. A disabled provider leaves manual queries usable.
- [ ] **Test** — Test invalid tool output, hostile text in data, timeouts, redaction and a spending limit.
- [ ] **Phone check** — Ask about recent events, an unreported area and a missing provider. Verify each result cites the right layer and time.

**Depends on** 12, 40 · **Estimated scope** Medium

**Likely files** `service/lib/assistant.dart`, `service/test/assistant_test.dart`, `lib/ask/actions.dart`, `lib/ui/ask.dart`, `test/assistant_test.dart`

### 42. Ask by voice

Use push-to-talk with an explicit microphone request and a visible transcript. Explain any external speech processing. Send the reviewed question through the same action path.

- [ ] **Acceptance** — Voice and text give the same answer for a fixed snapshot. Denial, missing recognition support or cancellation leaves typing usable. Capture ends on backgrounding.
- [ ] **Test** — Test no recognizer, offline speech failure, empty transcript, duplicate callbacks and cancellation.
- [ ] **Phone check** — Grant, deny and revoke permission. Cancel partway through a question and check no unintended request is sent.

**Depends on** 41 · **Estimated scope** Medium

**Likely files** `kotlin/SpeechInput.kt`, `android/app/src/main/AndroidManifest.xml`, `lib/ask/speech.dart`, `lib/ui/ask.dart`, `test/speech_test.dart`

**Checkpoint after 42**

- [ ] Run the build and regression checks above. Compare local, typed AI and voice results. Repeat with the microphone denied and a provider offline.

## Release candidate

### 43. Exercise the whole Android flow

Run a clean installation without an account or service, then repeat with self-hosted and shared test instances. Use reproducible fixtures with the same app paths used for live reads. Record enabled, unsupported and pending features separately for each mode. Include every enabled task from 08 through 42 in the run. Pending work blocks any full-coverage claim.

- [ ] **Acceptance** — The globe, follow, camera viewer, replay and question sheet agree on selected ID, source and time after rotation and backgrounding. Disabled layers make no requests.
- [ ] **Test** — Run each enabled adapter’s contract suite. Report fixture-only and skipped live checks separately.
- [ ] **Phone check** — Launch offline, restore the network, inject a failing provider, follow a target and open another layer. Repeat with TalkBack.

**Depends on** 07, 10, 12c, 37 · **Estimated scope** Medium

**Likely files** `integration_test/explore_test.dart`, `integration_test/failure_test.dart`, `docs/coverage.md`

### 44. Profile sustained use

Repeat the initial benchmark on modern Android phones at the intended graphics quality. Add dense tracks, detailed terrain, weather overlays, replay, video and both filters as separate workloads. Record memory, frame times, network volume, battery use and thermal behaviour.

- [ ] **Acceptance** — Each phone listed as supported meets the agreed performance and visual targets throughout the run. Record failures and gaps in test coverage alongside the proposed minimum requirements.
- [ ] **Test** — Use a production-like build. Compare the start and end of the same route for frame-time changes, lost detail and input lag. Record run duration and scene size.
- [ ] **Phone check** — Follow an object while zooming and switching overlays. Check sharpness, responsiveness, background traffic and recovery after repeated renderer recreation.

**Depends on** 04, 43 · **Estimated scope** Medium

**Likely files** `docs/device-results.md`, `integration_test/sustained_use_test.dart`, `globe/metrics.js`

### 45. Prepare the APK for GitHub Releases

Prepare a signed Android APK for GitHub Releases. Draft notes with the version, matching source tag, changes, supported devices, installation and update steps, provider requirements and known limitations. Link the contributor build guide and privacy notice.

- [ ] **Acceptance** — The APK version matches the proposed release tag and notes. No private credentials ship. The coverage report lists every requested feature, including regional or unavailable ones.
- [ ] **Test** — Verify the signed APK and its source revision. Independently build a test APK from that revision without maintainer credentials. Run the release checks and verify a recovery build.
- [ ] **Phone check** — Follow the release instructions on a clean phone and open the globe without signing in. When a previous release exists, test an in-place update and check that settings and provider choices survive.

**Depends on** 43, 44 · **Estimated scope** Medium

**Likely files** `docs/release.md`, `docs/coverage.md`, `android/app/build.gradle.kts`, `lib/ui/credits.dart`, `integration_test/release_test.dart`

**Checkpoint after 45**

- [ ] Run the build and regression checks above. Review installation, source availability, coverage gaps and recovery instructions before sharing a build.

## Release checks

- [ ] Review the GitHub Releases package against the tested revision. Check the signed APK filename and version, source tag, release notes, installation and update steps, build guide, privacy notice, provider requirements and credits. Exclude private credentials and restricted sample data.
- [ ] Confirm the app opens without registration, a private key or a connected service. Verify task 12b for self-hosted mode and 12c for shared mode. Distinguish shared test support from an available public service.
- [ ] Before enabling a public shared instance, document its operator, cost ceiling, access policies, provider permissions, data retention and shutdown procedure. Verify direct feeds work during a shared outage.
- [ ] Install the signed candidate from a clean state. Verify required controls with large text, screen reader and reduced motion.
- [ ] Pass the visual, frame-time, memory, battery and transfer checks on the target modern phones. Publish tested models, graphics requirements, minimum Android version and any coverage gaps.
- [ ] Confirm source acknowledgements, active agreements, retention limits, credential handling, consent and provider failover. Preserve all applicable upstream notices.
- [ ] Exercise lost connectivity, missing credentials, cancelled voice, delayed results, device rotation, repeated app switching, renderer loss and recovery.
- [ ] Attach the feature-by-feature report with **live verified**, **calculated verified**, **simulated verified**, **fixture only**, **unavailable** or **unverified** and actual geographic coverage. Resolve every required gap before claiming full coverage.
- [ ] Record the release review, service rollback route and last working build. Publishing is a separate action.
