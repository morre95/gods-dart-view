import * as C from '@cesium/engine';
import { Color, Cartesian3, Math as GeoMath } from '@cesium/core';

// All imagery, scripts and workers are packaged assets. Only Dart reads USGS.
const session = Number(location.hash.slice(1));
const host = window.GlobeHost;
const send = (kind, fields = {}) =>
  host.postMessage(JSON.stringify({ v: 1, session, kind, ...fields }));

function start() {
  if (!document.documentElement.clientWidth || !document.documentElement.clientHeight) return requestAnimationFrame(boot);
  const tiles = new C.UrlTemplateImageryProvider({
    url: 'cesium/Assets/Textures/NaturalEarthII/{z}/{x}/{reverseY}.jpg',
    tilingScheme: new C.GeographicTilingScheme(),
    maximumLevel: 2,
  });
  const layer = new C.ImageryLayer(tiles);
  layer.contrast = 1.18;
  layer.saturation = 1.12;
  const widget = new C.CesiumWidget('earth', {
    baseLayer: layer,
    scene3DOnly: true,
    msaaSamples: 1,
    orderIndependentTranslucency: false,
    skyBox: false,
    requestRenderMode: false,
    maximumRenderTimeChange: Infinity,
    showRenderLoopErrors: false,
    useBrowserRecommendedResolution: false,
  });
  const { scene, camera } = widget;
  scene.highDynamicRange = false;
  scene.globe.showGroundAtmosphere = false;
  scene.postProcessStages.fxaa.enabled = true;
  const control = scene.screenSpaceCameraController;
  control.minimumZoomDistance = 150000;
  control.maximumZoomDistance = 45000000;
  control.enableTilt = true;
  control.enableLook = false;
  scene.backgroundColor = Color.fromCssColorString('#060f19');

  scene.renderError.addEventListener(() => send('error'));
  scene.canvas.addEventListener('webglcontextlost', () => send('error'));
  const points = scene.primitives.add(new C.PointPrimitiveCollection());
  const home = () => {
    const aspect = Math.max(1, scene.canvas.clientWidth / scene.canvas.clientHeight);
    const scale = Math.max(1, scene.canvas.clientHeight / scene.canvas.clientWidth);
    const height = 6378137 * (Math.hypot(1, Math.max(aspect, scale) / (0.90 * Math.tan(Math.PI / 6))) - 1);
    return [-117, 24, height];
  };
  const setPose = pose => camera.setView({destination: Cartesian3.fromDegrees(...pose)});
  setPose(home());
  camera.moveEnd.addEventListener(() => {
    const p = camera.positionCartographic;
    send('camera', {pose: [GeoMath.toDegrees(p.longitude), GeoMath.toDegrees(p.latitude), p.height]});
  });
  let revision = -1;
  widget.screenSpaceEventHandler.setInputAction(({position}) => {
    const id = scene.pick(position, 16, 16)?.id;
    if (typeof id === 'string') send('pick', {id, revision});
  }, C.ScreenSpaceEventType.LEFT_CLICK);

  const halo = Color.fromCssColorString('#40220e');
  const amber = Color.fromCssColorString('#ffbc64');
  const red = Color.fromCssColorString('#ff684d');
  const mint = Color.fromCssColorString('#6de4d0');
  host.onmessage = event => {
    const msg = JSON.parse(event.data);
    if (msg.v !== 1 || msg.session !== session) return;
    if (msg.kind === 'markers' && msg.revision >= revision) {
      if (msg.first) {
        points.removeAll();
        revision = msg.revision;
      }
      for (const [id, lon, lat, mag, selected] of msg.rows) {
        points.add({
          id, position: Cartesian3.fromDegrees(lon, lat, 1000),
          pixelSize: selected ? 19 : Math.min(16, 7 + Math.max(0, mag)),
          color: selected ? mint : mag >= 4.5 ? red : amber,
          outlineColor: selected ? Color.WHITE : halo,
          outlineWidth: selected ? 3 : 1.5,
        });
      }
    } else if (msg.kind === 'restore') {
      setPose(msg.pose);
    } else if (msg.kind === 'home') {
      setPose(home());
    } else if (msg.kind === 'focus') {
      const destination = Cartesian3.fromDegrees(msg.lon, msg.lat, 4500000);
      camera.flyTo({destination, duration: msg.animate ? 0.9 : 0});
    }
    scene.requestRender();
  };
  tiles.errorEvent.addEventListener(() => send('error'));
  // Complete the initial tile load before signalling that the globe can be picked.
  let loaded = false;
  const ready = scene.postRender.addEventListener(() => {
    if (!scene.globe.tilesLoaded) return;
    if (!loaded) {
      loaded = true;
      return;
    }
    ready();
    scene.requestRenderMode = true;
    send('ready');
  });
}

function boot() {
  try {
    start();
  } catch {
    send('error');
  }
}
boot();
