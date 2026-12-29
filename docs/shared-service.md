# Shared GDV 02 replay

The shared option runs the same [v1 simulated flight](../service/README.md#snapshot-contract-v1) as self-hosting. The project operates no public endpoint. The fixture makes no live aircraft requests and incurs no upstream charges.

## Run two local operators

Start the [ordinary launcher](../service/README.md#run-and-test) on 8787. In another terminal under `service/`, prepare a separate file for the second process.

```sh
umask 077
cp -n .env.example .env.shared
```

In `.env.shared`, set `GDV_PORT=8788`, `GDV_USER_LIMIT=2` and `GDV_READ_LIMIT=3`. Generate two fresh, distinct 32-character lowercase hex codes for `GDV_REPLAY_SESSION` and `GDV_GUEST_SESSION`. Keep them separate from the first instance. Leave the optional demo key empty. Check for [environment overrides](../service/README.md#configuration-and-key-rotation), then start the second launcher.

```sh
dart run bin/server.dart --env-file .env.shared
```

Repeat the [sample request](../service/README.md#run-and-test) against port 8788, supplying each user's code privately. A code from 8787 should get 401. In a fresh minute, expect two successful primary reads followed by 429. The guest still gets the same positions once. The next guest request hits the three-read operator cap. Wait for `Retry-After` before retrying. Both sessions expire after 15 minutes. Stop the processes to revoke them and discard the private files.

The [service tests](../service/test/shared_test.dart) also check that the guest gets 403 for the keyed demo and that overlapping private reads return only the caller's positions. Private results bypass request sharing. Responses carry `Cache-Control: no-store`. The two users have separate request counters and both adapters draw from one process budget. A restart resets these counters.

Keep both listeners on loopback. Only a debug **Self-hosted** connection can use plain HTTP there. **Shared service** always requires trusted HTTPS. Review the [connection details](providers.md#connect-or-change-a-flight-service) before tapping **Test connection**. That action sends the first request to the selected operator. Enabling the service changes the active source. Playback sends a separate request. A refusal or outage never selects a different destination.

## Reproduce the Android switch

Use an isolated Android test installation that the Flutter runner can replace. The [integration test](../integration_test/provider_switch_test.dart) opts into **live direct USGS** and simulated aircraft. It needs internet access, the [Android build prerequisites](android.md#build-from-a-checkout), Bash, OpenSSL and socat with TLS support. Stop the manual launchers first. Use these synthetic codes only for the loopback test.

From the repository root, run the following in one terminal. The test needs two reads per user and four reads in total. Restart the processes for a fresh quota window before repeating.

```bash
(
  cd service || exit 1
  export GDV_USER_LIMIT=12 GDV_READ_LIMIT=40 GDV_GUEST_SESSION='' GDV_KEYED_FIXTURE_KEY=''
  GDV_PORT=8787 GDV_REPLAY_SESSION=$(printf 'a%.0s' {1..32}) dart run bin/server.dart &
  own=$!
  trap 'kill "$own" 2>/dev/null || true' EXIT
  GDV_PORT=8788 GDV_USER_LIMIT=2 GDV_READ_LIMIT=4 \
    GDV_REPLAY_SESSION=$(printf 'b%.0s' {1..32}) GDV_GUEST_SESSION=$(printf 'c%.0s' {1..32}) \
    dart run bin/server.dart
)
```

In another terminal at the root, set `DEVICE_ID` to the emulator ID. Create a disposable certificate with the exact loopback IP. The TLS listener uses bearer authentication at the service instead of requesting a client certificate. Only the test's shared HTTP client trusts the temporary public certificate. Hostname and chain checks remain enabled. The private key stays on the development machine.

```bash
umask 077
work=$(mktemp -d)
openssl req -x509 -newkey rsa:2048 -noenc -keyout "$work/loop.key" -out "$work/loop.pem" \
  -days 1 -subj /CN=127.0.0.1 -addext subjectAltName=IP:127.0.0.1
socat -d -d TCP4-LISTEN:18787,bind=127.0.0.1,reuseaddr,fork \
  TCP4:127.0.0.1:8787 2>"$work/own.log" &
plain=$!
socat -d -d OPENSSL-LISTEN:18788,pf=ip4,bind=127.0.0.1,reuseaddr,fork,cert="$work/loop.pem",key="$work/loop.key",verify=0 \
  TCP4:127.0.0.1:8788 2>"$work/shared.log" &
tls=$!
adb -s "$DEVICE_ID" reverse --no-rebind tcp:8787 tcp:18787
adb -s "$DEVICE_ID" reverse --no-rebind tcp:8788 tcp:18788
flutter test integration_test/provider_switch_test.dart -d "$DEVICE_ID" \
  --dart-define="GDV_SHARED_CERT=$(base64 -w0 "$work/loop.pem")"
grep -c 'accepting connection' "$work/own.log" "$work/shared.log"
```

Expect two self-hosted connections and five shared connections. The primary tests, plays and gets a quota refusal on the third call. The guest tests and plays. The test checks the displayed operators, identical positions, a direct earthquake refresh during the refusal, disconnect and reopening from storage. Recreating the widget tree exercises storage separately from a cold process restart.

Remove only the mappings you added, stop the relays and both launchers, discard the temporary directory and rebuild the ordinary debug app.

```bash
adb -s "$DEVICE_ID" reverse --remove tcp:8787
adb -s "$DEVICE_ID" reverse --remove tcp:8788
kill "$plain" "$tls"
rm -- "$work/loop.key" "$work/loop.pem" "$work/own.log" "$work/shared.log"
rmdir "$work"
flutter build apk --debug
```

## Verification on 29 December 2026

The Android 16 Pixel 9a emulator ran debug build 0.1.0+1 with WebView 159.0.8154.107. The [switch test](../integration_test/provider_switch_test.dart) passed with direct USGS and two loopback instances of the compiled service. Both modes plotted the same nine positions. The first shared request occurred on **Test connection**. The counters ended at two self-hosted and five shared connections. A direct USGS refresh succeeded during the primary user's 429 response cooldown. The guest could still test and play.

A separate x86-64 debug APK used the same temporary trust setup for the shared origin. During playback setup, removing only the shared port mapping produced **Service unavailable · Retry**. The self-hosted counter stayed at two. Restoring the mapping and tapping **Retry** displayed **Simulated · Shared service** and `https://127.0.0.1:8788`. A further play reached the primary quota. After guest playback, **Disconnect** removed the flight. A force-stop and Android-confirmed cold start showed direct USGS and no connected service. Opening Settings left the counters at two and five. The [widget tests](../test/providers_test.dart) separately simulated an old operator's delayed reply after switching.

This check used an emulator. No physical phone, live aircraft feed or public operator was involved.

## Before offering live access

- Name the operator, support contact, service address and shutdown procedure. Verify certificate renewal, incident response, session expiry and revocation. Keep provider credentials on the server and rotate them separately from user codes.
- Obtain written permission for the intended coverage, redistribution, caching, retention and number of users. Publish attribution, delays, restrictions, pricing and who pays before asking users to connect.
- Publish what the operator receives. For this sample that includes the network address, temporary bearer code, fixed bounds and row limit. Searches, camera position and earthquake data stay out of these requests. Specify who can access logs, what is retained, for how long and how to request deletion. Exclude credentials and private results from logs, traces and shared caches.
- Approve a hosting and provider budget. Set per-user limits, a durable spending ceiling across replicas and restarts, alerts and a cutoff that disables only the affected feed. The local read counter models one unit per attempted read. It cannot enforce a monetary ceiling in production.
- Verify that denied, expired and revoked sessions receive no results, private reads stay isolated and failures leave direct feeds usable. Rehearse shutting down the service, removing credentials and informing users. Require a new explicit choice before sending requests to another operator.
