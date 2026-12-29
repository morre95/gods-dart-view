import { BillboardCollection } from '@cesium/engine';
import { Cartesian3, Color } from '@cesium/core';
import { appearance } from './aircraft.mjs';
import { dotIcon, planeIcon } from './icons.js';

const maxFollowHeight = 1750000;

// Draws reported positions without predicting movement between reports.
export function createAircraft(scene, send) {
  const { camera } = scene;
  const planes = scene.primitives.add(new BillboardCollection({scene}));
  // Named images are stored once, however often the aircraft are replaced.
  const images = {plane: planeIcon('#ffffff'), dot: dotIcon('#ffffff')};
  let revision = -1, selectedID, following = null;

  function change(msg) {
    if (msg.revision < revision) return;
    if (msg.first) {
      planes.removeAll();
      revision = msg.revision;
      selectedID = undefined;
      following = msg.following ?? null;
    }
    for (const [id, lon, lat, height, direction, stale, selected] of msg.rows) {
      const look = appearance(direction, stale, selected);
      if (selected) selectedID = id;
      planes.add({
        id,
        position: Cartesian3.fromDegrees(lon, lat, height),
        width: look.size,
        height: look.size,
        rotation: look.rotation,
        alignedAxis: Cartesian3.UNIT_Z,
        color: Color.fromCssColorString(look.color),
      }).setImage(look.image, images[look.image]);
      if (id === following) {
        camera.cancelFlight();
        camera.setView({destination: Cartesian3.fromDegrees(lon, lat,
          Math.min(maxFollowHeight, camera.positionCartographic.height))});
      }
    }
  }

  function release() {
    if (following === null) return;
    following = null;
    send('aircraftRelease', {revision});
  }

  function pick(tap, nearest) {
    const id = nearest(planes, tap, selectedID);
    if (id === undefined) return false;
    send('aircraftPick', {id, revision});
    return true;
  }

  scene.canvas.addEventListener('pointermove', e => { if (e.buttons) release(); });
  scene.canvas.addEventListener('wheel', release);
  return {change, release, pick, get following() { return following !== null; }};
}
