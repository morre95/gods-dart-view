# Running Gods Dart View on Android

Explore recent earthquakes on a 3D Earth, try the [map layers and flight replay](maps-and-motion.md), or open the Helsinki city preview. It uses no account, token or server of your own. The basic map, city preview and simulated flight are packaged with the APK. Live reports require a connection to USGS. This app is for exploration and should never be used for emergency alerts.

## Build from a checkout

Install [Flutter with Android tooling](https://docs.flutter.dev/platform-integration/android/setup) and Node.js. The tested Linux setup used Flutter 3.50.3, Dart 3.14.3, Node 26.14.0, npm 11.21.3, Android Studio JBR 25 and Gradle 9.5.0. Use the Android SDK and Java installation reported by Flutter. The application ID is `io.github.morre95.gods_dart_view`. Android SDK platform versions follow Flutter's Gradle defaults.

Run from the repository root with network access for the initial dependency downloads.

```sh
npm ci --prefix globe --ignore-scripts
flutter pub get
flutter analyze
flutter test
node --test globe/*.test.mjs
flutter build apk --debug
(cd android && ./gradlew :app:testDebugUnitTest)
```

The Gradle test command uses your shell's JDK. Set `JAVA_HOME` to the JBR from Android Studio if it differs from Flutter's JDK. The APK is generated at `build/app/outputs/flutter-apk/app-debug.apk`. Use `flutter devices` and `flutter run -d DEVICE_ID` to run on a connected device. The [device checks](device-results.md) include a separate integration test. Rebuild the regular APK after integration testing because the test runner uses its own entry point.

The Android project currently uses debug signing. Do not distribute this build as a release. The [release checklist](../tasks/todo.md#release-candidate) covers signing and publication.

## Try it

1. Drag the globe. Use the crosshair in the toolbar to return home. The map is a low-resolution Natural Earth raster and will look soft when zoomed in.
2. Open the list beside **Earthquakes**. Search by place or USGS event ID. The newest reports are first. Choose one and tap **Show on globe**. Tap its white ring to reopen the record. The list also works while the renderer loads or if the renderer fails.
3. Open **Sources and credits** for publication and download times or switch to **Use sample data**. The three simulated records are fictional. The app remembers this choice. Choose **Use USGS data** to switch back.
4. To check disconnection, load a report and restart in airplane mode. The cached layer shows **Stale** with its age. Reconnect and use the refresh arrow or wait for the next scheduled check. Turn off the layer to stop polling and hide its points.
5. Open **Map layers** in the top bar. Enable **Satellite imagery** and **3D terrain**, wait for the layers to load, then choose **Visit the Alps**. To see the city without a connection, turn the online switches off and select **Helsinki in 3D**.
6. Press play beside **Flight replay**. Tap the aircraft or its name for details. Drag to release the camera, use the crosshair beside playback to follow again, or use the X to hide the aircraft.
7. Open the gear for **Data providers**. Choose direct USGS or sample earthquakes, or [test a flight service](providers.md) for GDV 02. Disconnect there to remove the service replay.

## Where the data goes

- The Flutter app reads the [USGS daily earthquake feed](https://earthquake.usgs.gov/earthquakes/feed/v1.0/summary/all_day.geojson) directly over HTTPS. This contacts USGS on first launch. Earthquake searches and selections stay on the device. No location permission is requested. USGS publishes [feed details](https://earthquake.usgs.gov/earthquakes/feed/v1.0/geojson.php) and [credit and reuse guidance](https://www.usgs.gov/information-policies-and-instructions/copyrights-and-credits).
- Optional online map layers start off. When enabled, the geographic tile requests reveal the viewed area and network address to NASA GIBS and/or Re:Earth. These providers do not receive the USGS search text. See [map source notes](maps-and-motion.md#data-and-credits) for the feeds and licenses.
- The list includes earthquakes of all reported magnitudes, excluding other event types. Missing magnitudes are shown as a dash. Red means M4.5 or greater. Amber includes smaller events and unreported magnitudes. USGS can revise or remove records. Coverage varies by region.
- The app validates the complete response, limits downloads to 8 MiB and times out after 15 seconds. The source time controls freshness. After a successful refresh the next check is in one minute. After failures it retries in one, two, then five minutes while visible. A failed refresh or a snapshot at least five minutes old is labelled stale. Snapshots at least 24 hours old are hidden. The saved copy is checked again on startup.
- Android private storage outside device backups holds the last accepted feed, fetch time, camera, selected ID and switches. Clear the app's local storage to erase these. A restart can restore the selected marker without reopening the sheet.
- Gradle bundles the pinned [CesiumJS](https://github.com/CesiumGS/cesium) engine with esbuild, its workers, [Natural Earth](https://www.naturalearthdata.com/about/terms-of-use/) tiles and the Cesium license and third-party notices. The globe uses a [local HTTPS origin](https://developer.android.com/develop/ui/views/layout/webapps/load-local-content) inside Android WebView. External page navigation is blocked. A WebGL-capable WebView with AndroidX message listener support is needed for the globe.

## Development

The [USB sample](providers.md#try-the-task-12a-sample-over-usb) works in the standard debug build. The separate [one-request debug prompt](../service/README.md#verify-on-android) still uses a build flag. The default build needs no service setup.

Edit the sources in `globe/` and rebuild the APK for scene changes. Flutter hot reload cannot update packaged web assets. Rerun npm installation after changes to the lockfile. Tests use synthetic data except for the separately documented manual live check. To roll back a local installation, reinstall the previous compatible build from the same signing identity. Reverting the implementation branch leaves the previous planning-only repository without an APK.
