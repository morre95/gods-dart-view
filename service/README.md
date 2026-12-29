# Local aircraft replay

Run a local copy of GDV 02, a fictional Pacific flight, with Dart and a temporary session code. No maintainer account, production key or hosting subscription is needed. Both adapters read the same in-memory flight. Neither makes upstream requests. Direct USGS updates and the bundled GDV 01 replay work independently.

## Run and test

From a clean checkout with Dart 3.14.3 or a compatible Dart 3 SDK, run the following commands. Initial package downloads need network access. The service has its own dependencies and analysis settings.

```sh
cd service
dart pub get --enforce-lockfile
dart analyze
dart test
umask 077
cp -n .env.example .env
```

Generate 32 random lowercase hexadecimal characters in a password manager. In your private `service/.env`, paste them after `GDV_REPLAY_SESSION=`. Leave `GDV_KEYED_FIXTURE_KEY` empty. The [example](.env.example) contains no secrets. Keep the local copy out of Git.

```sh
dart run bin/server.dart --env-file .env
```

Expect the loopback address and **Keyed demo: disabled**. The ordinary `fixture` is ready. Stop the process with Ctrl+C.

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

## Configuration and key rotation

The launcher reads a file only with `--env-file PATH`. Use a UTF-8 file up to 4 KiB, one unquoted `NAME=value` per line. Blank lines and lines beginning with `#` are ignored. Duplicate or unknown names fail startup. Shell commands and variable expansion are unsupported. Environment variables override the file, including empty values. If the variables are already set, run `dart run bin/server.dart` without a file.

| Setting | Purpose |
| --- | --- |
| `GDV_PORT` | Loopback port from 1 to 65535. Defaults to 8787. |
| `GDV_USER_LIMIT` | Maximum requests per user per minute, from 1 to 12. Defaults to 12. |
| `GDV_READ_LIMIT` | Maximum provider reads per minute across both users and adapters, from 1 to 40. Defaults to 40. |
| `GDV_SESSION_MINUTES` | Lifetime of both session codes, from 1 to 480. Defaults to 15. Use a longer value only on your own machine. |
| `GDV_FLIGHT_AREA` | Optional area for [live flights](#live-flights) as `latitude,longitude,radius`, with a radius of 1 to 250 nautical miles. Leave blank to turn them off. |
| `GDV_REPLAY_SESSION` | Required primary user's temporary code. Use a fresh 32-character lowercase hex value on each start. |
| `GDV_GUEST_SESSION` | Optional second user's code for `fixture` only. Leave blank for one user. A malformed code or one matching the primary code or demo key stops startup. |
| `GDV_KEYED_FIXTURE_KEY` | Optional, service-only demo value. Use a different random value of the same format. Never enter it on the phone. |

Use the `keyed-fixture` adapter to rehearse key management. It checks the format and presence of the demo key locally. It cannot validate real provider credentials. Keep API keys, client secrets and upstream refresh tokens on the service, outside the app, WebView, URLs and logs. No live adapter is enabled in this build.

1. **Add a demo key.** Set `GDV_KEYED_FIXTURE_KEY` in the private file. Restart with a fresh session code. Repeat the sample request above with `provider=keyed-fixture`. Expect HTTP 200, source `keyed-fixture` and type `replay`.
2. **Rotate it.** Replace the value with a new one, restart and repeat the check. For a future approved provider, issue the replacement at the provider first, verify the adapter, then revoke the old key there.
3. **Remove it.** Clear the field and unset any environment override. Restart. Requests for `keyed-fixture` now return 503. Repeat the original `provider=fixture` request to verify it still returns 200. Revoke any real credential at its issuer when retiring it.

The demo adapter stays disabled if its key is missing, malformed or matches the primary session code. Reusing the key as a guest code stops startup. Both adapters share the process quota and use separate pending reads. The phone requests only `fixture`.

## Session and quota rules

This is a single-process development service. Keep the plain HTTP listener on loopback and use a trusted development machine and USB connection. Do not expose it publicly. The primary and optional guest sessions expire 15 minutes after launch unless `GDV_SESSION_MINUTES` changes it. Stop with Ctrl+C to revoke both and restart with fresh codes. Keep session codes out of URLs, source files, build flags and logs. See the [two-user check](../docs/shared-service.md) for shared mode over HTTPS.

The service checks the session before reading the provider and again before returning the result. The default limits are 12 valid requests per user and 40 provider reads across users per minute. Both counters reset together one minute after the first accepted request. A failed provider read still consumes its slot. The first ten invalid session attempts in a separate one-minute window receive 401. Further invalid attempts receive 429 until that window ends. These in-memory limits reset on restart.

Only concurrent requests with identical bounds, limits and a matching public permission group can share a provider read. Each caller still spends a user request. Private requests always read separately. The service forgets pending results on completion, failure or timeout. The loader receives typed bounds and service-assigned permissions. There is no outbound networking path in the fixture. Live flights have [their own pace](#live-flights).

| HTTP status | Meaning |
| --- | --- |
| 401 | Missing, invalid, expired or revoked session |
| 403 | Session lacks replay permission, or a guest requested the keyed demo or live flights |
| 429 | Quota reached. `Retry-After` gives the remaining seconds. |
| 431 | Parsed header fields exceed 4 KiB |
| 502 or 504 | Provider failure or two-second read timeout |
| 503 | The requested demo adapter or live feed is disabled. With `Retry-After`, the live provider has no report yet. |

## Live flights

Set `GDV_FLIGHT_AREA`, for example `60.32,24.96,250` for the Helsinki region, and restart. The launcher then prints **Live flights: adsb.lol**. Read the [provider's terms and limits](../docs/feeds.md) first. This is the only setting that makes the service contact another host.

Send a bodyless `GET /v1/flights` with the same headers as the replay and no query. The operator's area applies to everyone, so a phone cannot send a location. Only the primary session may use it. Each request counts against that user's limit. The service asks adsb.lol at most once every 15 seconds, only when a user asks, and shares the result. These reads do not use `GDV_READ_LIMIT`.

A reply has `type: observed`, the provider's `timestamp`, the `area` and one entry in `rows` per aircraft. [Live feeds](../docs/feeds.md#what-each-value-means) defines the values. `truncated` and `omitted` disclose missing aircraft. `delayed` means the latest refresh failed and this is an earlier report.

For device checks without live data, run `dart run test/flight_server.dart`. It serves invented aircraft on port 8787 for the synthetic code of 32 letters `a`, then exhausts a pretend quota after eight reads.

## Snapshot contract v1

Send a bodyless `GET /v1/aircraft` with the configured host and port (default `Host: 127.0.0.1:8787`), a single `Authorization: Bearer <code>` header and a query of up to 256 encoded characters. Use each parameter once. Only `limit` is optional.

| Parameter | Accepted values |
| --- | --- |
| `provider` | `fixture` or the optional `keyed-fixture` |
| `west`, `east` | Finite longitude in degrees from −180 to 180. Width must be positive and at most 60°. A west value greater than east crosses the date line. |
| `south`, `north` | Finite latitude in degrees from −90 to 90. North must exceed south by at most 30°. |
| `limit` | Integer from 1 to 9, default 9. Applied once after filtering both sides of the date line. |

A successful request returns HTTP 200 and JSON with the fields shown above. The source-qualified ID identifies one simulated aircraft. The revision identifies the fixture data and stays constant across queries. The timestamp is the end of the full simulation, 1 January 2026 at 02:00 UTC. The client records its own fetch time.

- `extent` echoes the requested [west, south, east, north] bounds. Edges are inclusive. Longitudes ±180° refer to the same meridian.
- Each row is [UTC milliseconds since the Unix epoch, longitude, latitude, ellipsoid height in metres]. The full run has nine positions at 15-minute intervals starting at 00:00 UTC. Results are ordered by time.
- `truncated` indicates that the limit omitted matching positions. An area with no matches returns `rows: []` and `truncated: false`. There is no live coverage.
- Invalid parameters, duplicate or unknown keys, URLs and unknown providers return HTTP 400. Unknown paths return 404. Other methods return 405. Errors carry an `error` message and never count as a successful empty result.

## Verify on Android

Use the [Settings guide](../docs/providers.md#try-the-task-12a-sample-over-usb) to connect the normal debug app, change ports or disconnect without rebuilding. The following instructions cover the separate one-request debug prompt.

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

## Check a second instance

Leave the first service on 8787. In another terminal under `service/`, prepare a separate file and put a fresh session code in it. Leave the demo key empty.

```sh
umask 077
cp -n .env.example .env.second
# Edit .env.second before starting the process.
GDV_PORT=8788 dart run bin/server.dart --env-file .env.second
```

Repeat the sample request on 8788 using the second code. Both responses should contain the same positions and timestamps. Using the first code against the second service should return 401.

Use the same port for the app, both sides of the USB mapping and the server. The server verifies the exact HTTP host and port. From the repository root, run the following commands and choose **Play local replay** with the second code. Confirm the prompt names `127.0.0.1:8788`, then check the GDV 02 label and positions.

```sh
adb -s "$DEVICE_ID" reverse --no-rebind tcp:8788 tcp:8788
flutter run -d "$DEVICE_ID" --dart-define=GDV_LOCAL_REPLAY=true --dart-define=GDV_REPLAY_PORT=8788
adb -s "$DEVICE_ID" reverse --remove tcp:8788
```

Stop both servers when finished. Remove the disposable codes from both private files. Rebuild without the flags to restore the usual debug APK.

## Verification on 29 December 2026

The [integration test](../integration_test/local_replay_test.dart) passed on an Android 16 emulator and a Samsung SM-S921B running Android 17 (API 37, 1080 × 2340, Xclipse 940, WebView 159.0.8154.107). The phone used a temporary application ID with debug build 0.1.0+1. Both runs loaded nine fixes over USB or emulator port forwarding, checked the replay label and revision, verified the plotted latitude, crossed the date line and switched to the bundled flight. The temporary package and port forwarding were removed. Physical renderer profiling remains a [separate check](../docs/device-results.md#physical-phone-gate).

Task 12 repeated this path with an expired session, a permitted request and a rate limit on both devices. A separate disconnected request to a closed loopback port made one attempt and left GDV 01 available. Tests exercised the fixture only. Live upstream permissions and shared hosting remain open.

Task 12a used a clean source export, an empty Dart package cache and two regular launchers on 8787 and 8788. Each accepted its own code, rejected the other and returned identical GDV 02 snapshots. The disabled demo returned 503. The [launcher tests](test/launcher_test.dart) exercised adding, replacing and removing a synthetic demo key and checked responses and process output for both credentials. A debug APK built alongside the private files contained no service configuration or temporary session in its 375 assets.

On the Samsung, forwarding device port 8787 to host port 8788 triggered the expected host mismatch. Setting both ends and the debug client to 8788 passed both integration cases. The second launcher used the test client's synthetic session and `GDV_USER_LIMIT=1` for the rate-limit check. The isolated package and mappings were removed.
