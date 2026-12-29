import { Cartesian3 } from '@cesium/core';

// Triggered only by the integration test. Measure the globe separately from Flutter.
export function measureRoute(scene, points, home, done) {
  home();
  const times = [];
  let previous;
  let stop;
  const finish = () => {
    stop();
    times.sort((a,b) => a - b);
    done({
      points: points.length,
      frames: times.length,
      p95Ms: times[Math.ceil(times.length * 0.95) - 1] ?? null,
      over50Ms: times.filter(t => t > 50).length,
    });
  };
  stop = scene.postRender.addEventListener(() => {
    const now = performance.now();
    if (previous !== undefined) times.push(now - previous);
    previous = now;
  });
  scene.camera.flyTo({
    destination: Cartesian3.fromDegrees(-64, 40, 6000000),
    duration: 3, complete: finish, cancel: finish,
  });
  scene.requestRender();
}
