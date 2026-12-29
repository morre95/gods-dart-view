# Live feeds

Terms, limits and coverage of each live provider considered for the optional service. No live aircraft feed is connected in this version. [Data providers](providers.md) lists what the app uses today.

## adsb.lol, regional aircraft pilot

Reviewed on 29 December 2026 from the [API description](https://api.adsb.lol/docs), [API limits](https://www.adsb.lol/docs/open-data/api/) and [privacy and license page](https://www.adsb.lol/docs/privacy-license). Check them again before a release.

| Topic | What the provider states |
| --- | --- |
| Access | Open to everyone. A key is optional. |
| License | Open Database License (ODbL) 1.0. Credit adsb.lol and the license wherever the data appears. |
| Daily quota | 500 requests per IP address without a key, 1,000 with a requested free key, 7,200 for people who feed the network. |
| Over quota | HTTP 429 with `Retry-After`. The daily window is a fixed 24-hour block, not a midnight reset. |
| Area | A circle of up to 250 nautical miles (463 km) around a point. |
| Accuracy | Provided as is, without a guarantee of accuracy, completeness or availability. |

**Still to confirm.** Read the ODbL share-alike terms before publishing, storing or redistributing a database made from these reports. The provider makes no uptime commitment. A shared service needs its own quota and operator approval.

### How the service uses it

The code is in [`aircraft.dart`](../service/lib/aircraft.dart). It is not yet reachable through the service.

- The operator sets one area. A phone never sends a location, and every user shares the same report.
- The provider is asked at most once every 15 seconds, and only when a user asks. At that rate the keyless quota lasts about two hours a day.
- After HTTP 429 the service waits for `Retry-After`, or 15 minutes if the value is missing. Other failures wait 30 seconds, doubling to four minutes. Users keep seeing the last report, marked as delayed.
- At most 500 aircraft are returned, nearest first. A longer list is marked as truncated.

### What each value means

| Value | Meaning |
| --- | --- |
| Observation time | The provider's time minus the age of the position. A position is stale after one minute. |
| Altitude | Metres. Height above the WGS 84 ellipsoid where available, otherwise barometric altitude. The reference is always stated. |
| Speed | Ground speed in metres per second. |
| Direction | Degrees clockwise from true north. This is the track in the air and the heading on the ground. |
| Category | The type broadcast by the aircraft. Missing or unrecognized values stay unknown. |

Aircraft without a usable position are counted, not drawn. Surface vehicles and fixed obstacles are left out. The service withholds the callsign of an aircraft with a non-ICAO address or a privacy flag (PIA or LADD). Its identifier still contains the broadcast address, so the app must not display it.

Military aircraft are not labelled yet. Task 14 adds the provider's own classification.

## OpenSky

Disabled. [Operational use requires a written agreement](https://opensky-network.org/about/terms-of-use).
