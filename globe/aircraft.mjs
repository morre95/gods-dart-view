// Direction is degrees clockwise from true north. The icon faces east.
export function appearance(direction, stale = false, selected = false) {
  return {
    image: direction === null ? 'dot' : 'plane',
    rotation: direction === null ? 0 : (90 - direction) * Math.PI / 180,
    size: selected ? 40 : 26,
    color: selected ? '#ffffff' : stale ? '#93a3b5' : '#83ffea',
  };
}
