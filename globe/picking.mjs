// Project only on taps. Depth-buffer order can hide a selected point in a cluster.
export function nearest(points, tap, selected, project) {
  let nearestID;
  let best = 22;
  for (let i = 0; i < points.length; i++) {
    const point = points.get(i);
    const p = project(point.position);
    if (!p) continue;
    const distance = Math.hypot(p.x - tap.x, p.y - tap.y);
    if (point.id === selected && distance <= 10) return selected;
    if (distance < best) {
      nearestID = point.id;
      best = distance;
    }
  }
  return nearestID;
}
