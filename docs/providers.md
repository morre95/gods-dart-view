# Data providers

Tap the gear in the globe toolbar to open **Settings → Data providers**. Start with the map and bundled flight. Neither requires an account. Earthquakes use USGS directly by default. Choose **Use sample data** for offline earthquake examples.

| Layer | Operator and coverage | Cost and data sent |
| --- | --- | --- |
| Earthquakes | US Geological Survey, worldwide reports for the past day | Free. USGS sees your IP address and a request for the full daily feed. Searches stay on the phone. |
| GDV 01 | Gods Dart View, bundled simulated Pacific crossing | Free. Playback sends nothing. |
| GDV 02, self-hosted | You run the service. It serves a simulated North Pacific flight. | The fixture is free. Hosting and network charges may apply. |
| Live aircraft | [adsb.lol](feeds.md) through your connected service. Reported aircraft in the area chosen by the operator. | Free within the provider's quota. The phone sends the service its session code only. The service sends adsb.lol its own IP address and the area. |
| GDV 02, shared | The operator of the HTTPS host you supply. The same simulation is required. | Confirm identity, fees, limits, logging and retention with the operator before testing. The project offers no public instance. |

GDV 02 and live aircraft use the connected service. USGS, the bundled flight and [optional map layers](android.md#where-the-data-goes) keep their own sources.

The [shared service guide](shared-service.md) covers testing two users on loopback over HTTPS, the operator read cap and the checks required before offering live access. A quota refusal pauses the current test. Editing the session or destination lets you test a different connection. The server still enforces the original quota.

## Connect or change a flight service

1. Choose **Self-hosted** or **Shared service**. Use **Change service** to replace an existing connection or renew its session.
2. Enter the operator's HTTPS origin, for example `https://replay.example:8443`. Use a host and optional port only. Check the **Send to** address. The app verifies the certificate and refuses redirects. The v1 response cannot verify the business identity of a shared operator.
3. Enter a temporary session code from that operator. Use 32 lowercase hexadecimal characters. Keep upstream keys on the service. Changing the address or mode clears the code.
4. Choose **Test connection**. This sends one authenticated request. The app validates all nine positions, the simulation label, version, timestamps and coverage against the [v1 contract](../service/README.md#snapshot-contract-v1). Editing the form invalidates the test. A failed replacement leaves the current service selected.
5. Choose **Enable service**, then **Play service replay** on the globe. Hide any current flight first. Tap **Simulated replay · GDV 02** for its origin, revision and times.

Each test and each new playback uses one request. The operator sees your network address, a bearer session code and a fixed query for the fixture covering 40–60° N and 160° E to 160° W, limited to nine rows. The phone sends no search, camera position, GPS fix or earthquake data to the flight service. The app bypasses configured HTTP proxies and does not retry automatically. On expiry, get a fresh code. For a quota refusal, wait for the cooldown.

Use **Disconnect** to cancel pending work, drop the local session and clear the simulated service flight from memory and the globe. **Hide flight** clears the playback but keeps the active connection. The app saves neither service addresses, session codes nor flight responses to disk. A process restart starts disconnected. Server-side revocation is separate. Stop your development launcher to revoke its code immediately.

## Show live aircraft

The operator must [turn on live flights](../service/README.md#live-flights). After you enable the service, a **Live aircraft** switch appears above **Earthquakes**. It starts off.

1. Switch on **Live aircraft**. The app asks for a report about every 15 seconds while the layer is on and the app is open.
2. Tap an aircraft, or open the list and search by callsign or category. The sheet shows the age of the position, altitude reference, speed, direction, category and coverage.
3. Choose **Follow** to keep the camera on it. Aircraft jump to each new report. Drag the globe or tap **Release** to stop.

White marks the selected aircraft. Grey marks a position older than one minute. A dot means the direction is unknown. If a refresh fails, the last report stays visible as **Stale** for up to ten minutes. If the session has expired, renew it in Settings.

## Try the task 12a sample over USB

Use a trusted machine and test Android device. Keep the [development launcher](../service/README.md#run-and-test) on loopback. Start it with a fresh private session and the default limits. The service listens for plain HTTP on the machine. Only debug builds accept this exact loopback host with an explicit port, only in self-hosted mode.

```sh
adb -s "$DEVICE_ID" reverse --no-rebind tcp:8787 tcp:8787
```

Open the normal debug app, choose **Self-hosted** and use `http://127.0.0.1:8787`. Follow the steps above. For another instance use its own port at both ends of the USB mapping and in Settings. No build flags are needed. Disconnect, stop the launcher and remove only the mapping you added.

```sh
adb -s "$DEVICE_ID" reverse --remove tcp:8787
```

For remote use, the operator must provide a trusted HTTPS endpoint serving the same authenticated `GET /v1/aircraft` contract. The development launcher checks its exact loopback Host header and provides no TLS or public hosting.

## Reproduce the Android test

Use an emulator or test installation that the Flutter runner can replace. Build [from a checkout](android.md#build-from-a-checkout) first. On an isolated machine start the regular launcher with a synthetic test-only code and a fresh quota window. Never reuse this code for another service.

```bash
cd service
dart pub get
GDV_REPLAY_SESSION=$(printf 'a%.0s' {1..32}) GDV_PORT=8787 GDV_USER_LIMIT=12 dart run bin/server.dart
```

In another terminal, from the repository root, forward the port and run the test. The define opts the test runner into the loopback check. The app's Settings control is always available.

```sh
adb -s "$DEVICE_ID" reverse --no-rebind tcp:8787 tcp:8787
flutter test integration_test/providers_test.dart -d "$DEVICE_ID" --dart-define=GDV_PROVIDER_CHECK=true
adb -s "$DEVICE_ID" reverse --remove tcp:8787
flutter build apk --debug
```

Stop the test launcher. The test uses sample earthquakes, checks the plotted flight and its labels, disconnects, recreates the app from private storage and plays GDV 01. The request count must stay at two.

## Verification on 29 December 2026

The [Android test](../integration_test/providers_test.dart) passed on an Android 16 emulator. A separate isolated debug build also passed a process restart. A loopback relay counted two connections in total, one for testing and one for playing GDV 02. After disconnect and a cold launch, Settings showed no service and opening it caused no new connection.

A separate local TLS check used two temporary servers with a certificate trusted only in the test process. An untrusted handshake failed, a redirect reached no second host, and switching succeeded with a distinct session. No live operator or paid feed was used.
