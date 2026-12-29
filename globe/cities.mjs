export function cityAllowed(manifest) {
  const grant = manifest?.extras;
  const rows = manifest?.root?.children;
  return grant?.license === 'https://creativecommons.org/licenses/by/4.0/' &&
    grant.credit === 'City of Helsinki, 2017' &&
    Number.isInteger(grant.bytes) && grant.bytes > 0 && grant.bytes <= 2 * 1024 * 1024 &&
    Array.isArray(rows) && rows.length === 16 && !manifest.root.content &&
    rows.every(tile => !tile.children && !tile.contents &&
      /^L18_0121100[0-3]{2}\.b3dm$/.test(tile.content?.uri));
}

// No external provider or key. Read only the fixed, reviewed 16-tile city sample.
export function cityLoader(scene, Tileset, visit, credit) {
  return async (ready, fail, current) => {
    const url = 'helsinki/tileset.json';
    const response = await fetch(url);
    if (!response.ok || !cityAllowed(await response.json())) return fail();
    if (!current()) return;
    const mesh = await Tileset.fromUrl(url, {
      cacheBytes: 32 * 1024 * 1024, maximumCacheOverflowBytes: 0,
      preloadWhenHidden: false, preloadFlightDestinations: false,
    });
    if (!current()) {
      mesh.destroy();
      return;
    }
    const camera = scene.camera;
    const destination = camera.positionWC.clone();
    const { heading, pitch, roll } = camera;
    const control = scene.screenSpaceCameraController;
    const minimum = control.minimumZoomDistance;
    control.minimumZoomDistance = 70;
    mesh.tileFailed.addEventListener(() => queueMicrotask(fail));
    mesh.tileLoad.addEventListener(() => ready());
    scene.primitives.add(mesh);
    credit('city','City of Helsinki 2017 (CC BY 4.0)');
    visit();
    scene.requestRender();
    return () => {
      scene.primitives.remove(mesh);
      control.minimumZoomDistance = minimum;
      credit('city');
      if (camera.positionCartographic.height < 1500) {
        camera.setView({destination,orientation:{heading,pitch,roll}});
      }
      scene.requestRender();
    };
  };
}
