# Maps and motion

[Android build guide](android.md) · [Implementation checklist](../tasks/todo.md#maps-and-motion) · 29 December 2026

<img src="images/alps.png" alt="The Alps with NASA Blue Marble imagery and Re:Earth elevation" width="240"> <img src="images/helsinki.png" alt="A textured 3D model of Helsinki's Senate Square" width="240"> <img src="images/replay.png" alt="The simulated flight heading east along the Aleutian Islands with the camera following" width="240">

## Try the new controls

**Online relief.** Open the stacked layers icon. Turn on **Satellite imagery** and **3D terrain**. Wait for both to show **On**, then tap **Visit the Alps** for an oblique view near the Matterhorn. Drag or pinch to explore. Each switch is independent. A tile error drops only the affected source. Switch that layer on again to retry. Reset the camera from the toolbar to see the globe.

**Offline buildings.** Open **Helsinki in 3D** to visit Senate Square. The sample covers a few blocks. Its edges are visible if you zoom out. Toggle it off to release the mesh. When still close to the city, the previous camera is restored. The app includes no worldwide photorealistic city service.

**Flight replay.** Tap play in the bottom card. The fictional GDV 01 flight uses nine fixes at 15-minute intervals over the North Pacific. A two-hour route plays in 40 seconds. Tap the aircraft or its label to see the current interpolated coordinates. Drag the globe or use the tracking button to release the camera. Tap the tracking button again to follow. Playback pauses in the background. Reduced-motion mode starts with a fixed overview. The aircraft stops at the last fix. Use replay to start over, or hide it with the X. Starting the flight closes the local Helsinki preview.

## Data and credits

| Layer | Source and extent | Behavior |
| --- | --- | --- |
| Base map | [Natural Earth](https://www.naturalearthdata.com/about/terms-of-use/), public domain | Always available locally. |
| Satellite | [NASA EOSDIS GIBS](https://worldview.earthdata.nasa.gov/) Blue Marble shaded relief and bathymetry. [WMTS capabilities](https://gibs.earthdata.nasa.gov/wmts/epsg3857/best/1.0.0/WMTSCapabilities.xml) list GoogleMapsCompatible_Level8. | A static satellite mosaic that gets soft at close range. |
| Elevation | [Re:Earth Terrain](https://terrain.reearth.land/) serving [Mapterhorn](https://mapterhorn.com/) under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/), with EGM2008 from NGA. | Quantized meshes with ellipsoid heights. Water masks are disabled. Re:Earth is a best-effort public service. |
| 3D city | © City of Helsinki 2017, [reality mesh](https://hri.fi/data/api/3/action/package_show?id=helsingin-3d-kaupunkimalli) under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). [Subset and changes](../globe/helsinki/NOTICE.md). | The app loads a simplified local index and 16 original tiles totalling 1,663,492 bytes. No external city requests, key, or billable city API. The manifest must match the approved credit, license, local filenames and 2 MiB data cap. |
| Replay | Project-generated sample in [tracks.mjs](../globe/tracks.mjs) | Simulated positions with longitude wrapping, input validation and a 20-minute gap limit. No live aircraft data or identities. |

The two online switches start off on each app launch. Enabling one contacts that provider for the area viewed. Cesium selects tiles for the current camera. The app does no bulk download. The Android host permits only the fixed tile paths and local packaged files. Page navigation is blocked, the Flutter message bridge is bound to the local main frame and no provider credentials are embedded.

## Verification

A fresh export of the implementation at `aaf7ba4` built a debug APK with the [build guide](android.md). Static analysis passed. Tests covered 17 Flutter cases, nine JavaScript cases and three Android host cases. Run the two device tests separately on a connected Android target after installing dependencies.

```sh
flutter test integration_test/maps_motion_test.dart -d DEVICE_ID
flutter test integration_test/globe_test.dart -d DEVICE_ID
flutter build apk --debug
```

Both integration tests passed on an Android 16 API 36 emulator using WebView 133, SwiftShader and an 810 × 1818 display. The first loads the packaged city and checks replay, release, pause, hide and restart with the online layers off. The second runs the existing marker benchmark and exercises the renderer recovery message.

Manual emulator checks covered the following cases.

- Loaded both live map sources over the Alps. After enabling airplane mode and moving to an uncached area, each failed layer reported its own state. The local map and earthquake markers remained visible. Re-enabling the layers after reconnecting restored them.
- Opened Helsinki in airplane mode, inspected the textured buildings and toggled the preview off. The earlier globe view returned.
- Tapped the simulated flight at 174.43° E and saw 176.60° W after crossing the date line. Pausing, releasing and reattaching the camera, hiding the aircraft, replaying, and stopping at 40 seconds worked. Repeated the flight with satellite imagery and terrain on.

The debug emulator took 7.83 seconds to reach the first ready signal in the renderer check. Its globe frame intervals at the 95th percentile were 254 ms with one marker and 444 ms with 1,000 markers. These slow software-renderer results do not meet the [proposed physical-device targets](device-results.md#physical-phone-gate). Physical GPU profiling, marker height checks on steep slopes and TalkBack verification remain open.
