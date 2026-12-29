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

## Before offering live access

- Name the operator, support contact, service address and shutdown procedure. Verify certificate renewal, incident response, session expiry and revocation. Keep provider credentials on the server and rotate them separately from user codes.
- Obtain written permission for the intended coverage, redistribution, caching, retention and number of users. Publish attribution, delays, restrictions, pricing and who pays before asking users to connect.
- Publish what the operator receives. For this sample that includes the network address, temporary bearer code, fixed bounds and row limit. Searches, camera position and earthquake data stay out of these requests. Specify who can access logs, what is retained, for how long and how to request deletion. Exclude credentials and private results from logs, traces and shared caches.
- Approve a hosting and provider budget. Set per-user limits, a durable spending ceiling across replicas and restarts, alerts and a cutoff that disables only the affected feed. The local read counter models one unit per attempted read. It cannot enforce a monetary ceiling in production.
- Verify that denied, expired and revoked sessions receive no results, private reads stay isolated and failures leave direct feeds usable. Rehearse shutting down the service, removing credentials and informing users. Require a new explicit choice before sending requests to another operator.
