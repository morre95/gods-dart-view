# Local aircraft replay

GDV 02 is a fictional Pacific flight. The Dart service listens on `127.0.0.1:8787` and requires a temporary session code. The only approved source is an in-memory fixture. There are no provider keys, external destinations or upstream requests. Direct USGS updates and the bundled GDV 01 replay work independently.

## Run and test

From the repository root with Dart 3.14.3 or a compatible Dart 3 SDK, run the following commands. The service has its own dependencies and analysis settings.

```sh
cd service
dart pub get
dart analyze
dart test
```

Generate a fresh 32-character lowercase hexadecimal value in a password manager. Use this disposable code only for the local fixture. In Bash, start the service from `service/` with the following command. The code is read without echo and passed to the server through its environment.

```bash
(
  read -rsp 'Temporary session code: ' GDV_REPLAY_SESSION
  echo
  export GDV_REPLAY_SESSION
  dart run bin/server.dart
)
```

In a second Bash terminal, use the same code. The example sends the header on standard input to keep the value out of the command line. The box crosses the date line and contains three positions. The limit selects the first two.

```bash
(
  read -rsp 'Temporary session code: ' code
  echo
  printf 'Authorization: Bearer %s\n' "$code" |
    curl --noproxy '*' -fsS --header @- 'http://127.0.0.1:8787/v1/aircraft?provider=fixture&west=175&south=40&east=-175&north=60&limit=2'
)
```

```json
{
  "version": 1,
  "source": "fixture",
  "id": "fixture:GDV02",
  "type": "replay",
  "timestamp": 1767232800000,
  "revision": 1,
  "extent": [175, 40, -175, 60],
  "truncated": true,
  "rows": [
    [1767228300000, 176, 49, 10800],
    [1767229200000, -180, 50, 10800]
  ]
}
```

## Session and quota rules

This is a single-process development service. Keep the plain HTTP listener on loopback and use a trusted development machine and USB connection. Do not expose it publicly. The launcher accepts one local session for 15 minutes. Stop with Ctrl+C to revoke it and restart with a fresh code. The launcher refuses to start without a valid code. Keep session codes out of URLs, source files, build flags and logs.

The service checks the session before reading the provider and again before returning the result. A user can make 12 valid requests per minute. All users share a budget of 40 provider reads per minute. Both counters reset together one minute after the first request. The first ten invalid session attempts in a separate one-minute window receive 401. Further invalid attempts receive 429 until that window ends. These in-memory limits reset on restart.

Only concurrent requests with identical bounds, limits and a matching public permission group can share a provider read. Each caller still spends a user request. Private requests always read separately. The service forgets pending results on completion, failure or timeout. The loader receives typed bounds and service-assigned permissions. There is no outbound networking path in the fixture.

| HTTP status | Meaning |
| --- | --- |
| 401 | Missing, invalid, expired or revoked session |
| 403 | Session lacks replay permission |
| 429 | Quota reached. `Retry-After` gives the remaining seconds. |
| 431 | Parsed header fields exceed 4 KiB |
| 502 or 504 | Provider failure or two-second read timeout |

## Snapshot contract v1

Send a bodyless `GET /v1/aircraft` with `Host: 127.0.0.1:8787`, a single `Authorization: Bearer <code>` header and a query of up to 256 encoded characters. Use each parameter once. Only `limit` is optional.

| Parameter | Accepted values |
| --- | --- |
| `provider` | `fixture` |
| `west`, `east` | Finite longitude in degrees from −180 to 180. Width must be positive and at most 60°. A west value greater than east crosses the date line. |
| `south`, `north` | Finite latitude in degrees from −90 to 90. North must exceed south by at most 30°. |
| `limit` | Integer from 1 to 9, default 9. Applied once after filtering both sides of the date line. |

A successful request returns HTTP 200 and JSON with the fields shown above. The source-qualified ID identifies one simulated aircraft. The revision identifies the fixture data and stays constant across queries. The timestamp is the end of the full simulation, 1 January 2026 at 02:00 UTC. The client records its own fetch time.

- `extent` echoes the requested [west, south, east, north] bounds. Edges are inclusive. Longitudes ±180° refer to the same meridian.
- Each row is [UTC milliseconds since the Unix epoch, longitude, latitude, ellipsoid height in metres]. The full run has nine positions at 15-minute intervals starting at 00:00 UTC. Results are ordered by time.
- `truncated` indicates that the limit omitted matching positions. An area with no matches returns `rows: []` and `truncated: false`. There is no live coverage.
- Invalid parameters, duplicate or unknown keys, URLs and unknown providers return HTTP 400. Unknown paths return 404. Other methods return 405. Errors carry an `error` message and never count as a successful empty result.

## Verify on Android

Follow the [Android build guide](../docs/android.md#build-from-a-checkout) first. Use a test device or emulator where the normal development package can be replaced. With the regular service running, set `DEVICE_ID` to a device listed by `flutter devices` and run from the repository root.

```sh
adb -s "$DEVICE_ID" reverse --no-rebind tcp:8787 tcp:8787
flutter run -d "$DEVICE_ID" --dart-define=GDV_LOCAL_REPLAY=true
```

The manual app defaults to direct USGS access. Tap **Play local replay**, enter the temporary session code and choose **Load replay**. The app uses the code for one request and does not save it. Tap **Simulated replay · GDV 02** to see the revision, bounds, replay end and fetch time. Hide the flight to discard it. Use the original play icon to start GDV 01 offline.

Only the opt-in debug build offers this control. Each confirmed request covers 160° E to 160° W, 40–60° N with a nine-row limit. The Dart client bypasses proxies, rejects redirects and requires a complete replay within four seconds and 4 KiB. It never retries automatically. A rate limit disables the button for the requested 1–60 second cooldown. Offline play and earthquake refresh remain available.

For automated checks, stop the regular server and run `dart run test/device_server.dart` in `service/`. This test-only process uses synthetic sessions and a single request per minute. Restart it before each run. Keep the port mapping above and run from the repository root in another terminal. The test runner installs its own APK and uses sample earthquakes.

```sh
flutter test integration_test/local_replay_test.dart -d "$DEVICE_ID" --dart-define=GDV_LOCAL_REPLAY=true
```

After the check, stop the test server, remove the mapping you added and rebuild the regular APK without the flag.

```sh
adb -s "$DEVICE_ID" reverse --remove tcp:8787
flutter build apk --debug
```

## Verification on 29 December 2026

The [integration test](../integration_test/local_replay_test.dart) passed on an Android 16 emulator and a Samsung SM-S921B running Android 17 (API 37, 1080 × 2340, Xclipse 940, WebView 159.0.8154.107). The phone used a temporary application ID with debug build 0.1.0+1. Both runs loaded nine fixes over USB or emulator port forwarding, checked the replay label and revision, verified the plotted latitude, crossed the date line and switched to the bundled flight. The temporary package and port forwarding were removed. Physical renderer profiling remains a [separate check](../docs/device-results.md#physical-phone-gate).

Task 12 repeated this path with an expired session, a permitted request and a rate limit on both devices. A separate disconnected request to a closed loopback port made one attempt and left GDV 01 available. Tests exercised the fixture only. Live upstream permissions and shared hosting remain open.
