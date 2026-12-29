function draw(path, fill) {
  const canvas = document.createElement('canvas');
  canvas.width = canvas.height = 96;
  const g = canvas.getContext('2d');
  // Outlined for contrast against snow and dark ocean.
  g.strokeStyle = '#041b2b';
  g.lineJoin = 'round';
  g.lineWidth = 6;
  g.stroke(path);
  g.fillStyle = fill;
  g.fill(path);
  return canvas;
}

// Eastbound aircraft.
export const planeIcon = fill => draw(new Path2D(
  'M88 48 Q87 41 72 41 L59 41 L35 9 L25 9 L38 41 L19 43 L10 32 L5 32 L9 48 L5 64 L10 64 L19 53 L38 55 L25 87 L35 87 L59 55 L72 55 Q87 55 88 48 Z'), fill);

export function dotIcon(fill) {
  const path = new Path2D();
  path.arc(48, 48, 26, 0, 2 * Math.PI);
  return draw(path, fill);
}
