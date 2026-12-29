import { cityLoader } from './cities.mjs';
import { Cesium3DTileset, CesiumTerrainProvider, UrlTemplateImageryProvider } from '@cesium/engine';
import { Cartesian3, Cartographic, HeadingPitchRange, Matrix4 } from '@cesium/core';
import { Layer } from './layers.mjs';

const nasa = 'https://gibs.earthdata.nasa.gov/wmts/epsg3857/best/' +
  'BlueMarble_ShadedRelief_Bathymetry/default/GoogleMapsCompatible_Level8/{z}/{y}/{x}.jpeg';
const elevation = 'https://terrain.reearth.land/cesium-mesh/ellipsoid/';

// Keep the bundled base and elliptic surface alive for independent fallback.
export function createMaps(scene, points, send) {
  const globe = scene.globe;
  const flat = scene.terrainProvider;
  const layers = new Map();
  const credits = document.querySelector('small');
  const labels = new Map();
  function credit(id, text) {
    if (text) labels.set(id, text);
    else labels.delete(id);
    credits.textContent = [labels.has('satellite') ? '' : 'Natural Earth', ...labels.values()]
      .filter(Boolean).join(' · ');
  }
  function updateHeights() {
    for (let i = 0; i < points.length; i++) {
      const point = points.get(i);
      const p = Cartographic.fromCartesian(point.position);
      const height = scene.terrainProvider === flat ? 0 : globe.getHeight(p) ?? 0;
      point.position = Cartesian3.fromRadians(p.longitude, p.latitude, height + 12);
    }
    scene.requestRender();
  }
  globe.tileLoadProgressEvent.addEventListener(count => {
    if (!count && scene.terrainProvider !== flat) updateHeights();
  });

  // Let Cesium choose visible tiles. Release the failed source outside the render callback.
  function watch(provider, ready, fail, cleanup) {
    const stopErrors = provider.errorEvent.addEventListener(() => queueMicrotask(fail));
    let frames = 0;
    const stop = scene.postRender.addEventListener(() => {
      if (++frames > 1 && globe.tilesLoaded) {
        stop();
        ready();
      } else {
        scene.requestRender();
      }
    });
    scene.requestRender();
    return () => {
      stop();
      stopErrors();
      cleanup();
      scene.requestRender();
    };
  }
  const sources = {
    city: cityLoader(scene, Cesium3DTileset,
      () => lookAt(scene.camera, 24.95274, 60.16963, 39, -1.02, 170), credit),
    satellite(ready, fail) {
      const provider = new UrlTemplateImageryProvider({
        url: nasa, maximumLevel: 8, hasAlphaChannel: false,
      });
      const overlay = scene.imageryLayers.addImageryProvider(provider);
      credit('satellite', 'NASA GIBS · Blue Marble');
      return watch(provider, ready, fail, () => {
        scene.imageryLayers.remove(overlay, true);
        credit('satellite');
      });
    },
    async terrain(ready, fail, current) {
      const provider = await CesiumTerrainProvider.fromUrl(elevation, {
        requestWaterMask: false, requestVertexNormals: false,
      });
      if (!current()) return;
      scene.terrainProvider = provider;
      credit('terrain', 'Re:Earth Terrain · Mapterhorn (CC BY 4.0)');
      return watch(provider, ready, fail, () => {
        scene.terrainProvider = flat;
        updateHeights();
        credit('terrain');
      });
    },
  };
  function change({ layer, enabled, revision }) {
    if (!Object.hasOwn(sources, layer)) return;
    layers.get(layer)?.disable();
    layers.delete(layer);
    if (!enabled) return;
    const active = new Layer(status => send('layer', {layer, revision, status}));
    layers.set(layer, active);
    active.enable(sources[layer]);
  }
  return {change, updateHeights};
}

export function lookAt(camera, lon, lat, height, pitch, range) {
  camera.cancelFlight();
  camera.lookAt(Cartesian3.fromDegrees(lon,lat,height), new HeadingPitchRange(0, pitch, range));
  camera.lookAtTransform(Matrix4.IDENTITY);
}
