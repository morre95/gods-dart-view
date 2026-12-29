import { BillboardCollection, Material, PolylineCollection } from '@cesium/engine';
import { Cartesian3, Color, EllipsoidalOccluder } from '@cesium/core';
import { replayPath, totalSeconds } from './tracks.mjs';

function aircraftIcon() {
  const canvas = document.createElement('canvas');
  canvas.width = canvas.height = 96;
  const g = canvas.getContext('2d');
  // Eastbound aircraft, outlined for contrast against snow and dark ocean.
  const path = new Path2D('M88 48 Q87 41 72 41 L59 41 L35 9 L25 9 L38 41 L19 43 L10 32 L5 32 L9 48 L5 64 L10 64 L19 53 L38 55 L25 87 L35 87 L59 55 L72 55 Q87 55 88 48 Z');
  g.strokeStyle = '#041b2b';
  g.lineJoin = 'round';
  g.lineWidth = 6;
  g.stroke(path);
  g.fillStyle = '#83ffea';
  g.fill(path);
  return canvas;
}

const position = fix => Cartesian3.fromDegrees(fix.lon, fix.lat, fix.height);

export function createReplay(scene, send) {
  const { camera } = scene;
  let points, route, plane, stop, before, revision, positionAt;
  let elapsed = 0, last = 0, playing = false, following = false;
  let lastReport = -1;

  function report(fix) {
    lastReport = Math.floor(elapsed);
    send('flight',{revision, elapsed, lon:fix.lon, lat:fix.lat, following});
  }
  function release() {
    if (!following) return;
    following = false;
    report(positionAt(elapsed));
  }
  function frame(force = false) {
    if (!plane || (!playing && !force)) return;
    const now = performance.now();
    if (playing) elapsed = Math.min(totalSeconds, elapsed + (now - last) / 1000);
    last = now;
    const fix = positionAt(elapsed);
    if (fix.stopped) playing = false;
    plane.position = position(fix);
    if (following) {
      camera.setView({destination: Cartesian3.fromDegrees(fix.lon, fix.lat, 1750000)});
    }
    const ahead = positionAt(Math.min(totalSeconds, elapsed + 0.1));
    const a = scene.cartesianToCanvasCoordinates(plane.position);
    const b = scene.cartesianToCanvasCoordinates(position(ahead));
    if (a && b && !fix.stopped) plane.rotation = Math.atan2(a.y - b.y, b.x - a.x);
    if (force || Math.floor(elapsed) !== lastReport) report(fix);
    scene.requestRender();
  }

  function show() {
    before = {destination: camera.positionWC.clone(),
      orientation: {heading:camera.heading,pitch:camera.pitch,roll:camera.roll}};
    route = scene.primitives.add(new PolylineCollection());
    const path = Array.from({length: 81}, (_,i) => position(positionAt(i / 2)));
    route.add({positions:path,width:3,material:Material.fromType('Color',{
      color:Color.fromCssColorString('#64ead7'),
    })});
    points = scene.primitives.add(new BillboardCollection({scene}));
    plane = points.add({position:path[0],image:aircraftIcon(),width:40,height:40});
    stop = scene.preUpdate.addEventListener(() => frame());
  }
  function hide() {
    if (!plane) return;
    stop();
    scene.primitives.remove(points);
    scene.primitives.remove(route);
    plane = points = route = positionAt = undefined;
    if (following) camera.setView(before);
    following = playing = false;
    scene.requestRender();
  }
  function change(msg) {
    if (msg.action === 'hide') return hide();
    if (msg.action === 'start' || msg.action === 'restore') {
      const path = replayPath(msg.rows);
      if (!path) return;
      if (plane) hide();
      positionAt = path;
      show();
      elapsed = msg.elapsed;
      if (!msg.following && msg.action === 'start') {
        camera.setView({destination: Cartesian3.fromDegrees(180,51,5050000)});
      }
    }
    if (!plane) return;
    revision = msg.revision;
    playing = msg.playing;
    following = msg.following;
    if (following) camera.cancelFlight();
    last = performance.now();
    frame(true);
  }
  function pick(tap) {
    if (!plane) return false;
    const horizon = new EllipsoidalOccluder(scene.globe.ellipsoid, camera.positionWC);
    const p = scene.cartesianToCanvasCoordinates(plane.position);
    if (!p || !horizon.isPointVisible(plane.position) ||
        Math.hypot(p.x-tap.x,p.y-tap.y)>24) return false;
    report(positionAt(elapsed));
    send('flightPick',{revision});
    return true;
  }
  scene.canvas.addEventListener('pointermove', e => { if(e.buttons) release(); });
  scene.canvas.addEventListener('wheel',release);
  return {change, release, pick, get following(){return following;}};
}
