// Fixes are [UTC milliseconds, longitude, latitude, ellipsoid height in metres].
export function validRun(rows, maxGap = 20 * 60 * 1000) {
  const valid = [];
  for (const row of rows) {
    if (!Array.isArray(row) || row.length !== 4 || !row.every(Number.isFinite)) continue;
    const [time,lon,lat] = row;
    if (Math.abs(lon) > 180 || Math.abs(lat) > 90) continue;
    if (valid.length) {
      const dt = time - valid.at(-1)[0];
      if (dt <= 0) continue;
      if (dt > maxGap) break;
    }
    valid.push(row);
  }
  return valid;
}

const wrap = degrees => ((degrees + 540) % 360) - 180;

export function sampleAt(rows, time) {
  if (!rows.length || !Number.isFinite(time) || time < rows[0][0]) return null;
  const next = rows.findIndex(row => row[0] > time);
  if (next < 0) {
    const [,lon,lat,height] = rows.at(-1);
    return {lon,lat,height,stopped:true};
  }
  const a = rows[next-1], b = rows[next];
  const fraction = (time - a[0]) / (b[0] - a[0]);
  return {
    lon: wrap(a[1] + wrap(b[1] - a[1]) * fraction),
    lat: a[2] + (b[2] - a[2]) * fraction,
    height: a[3] + (b[3] - a[3]) * fraction,
    stopped: false,
  };
}

// A fictional two-hour Pacific crossing, sampled at fifteen-minute intervals.
export const flight = validRun([
  [165,48.5],[168.5,49.5],[172.1,50.4],[175.9,51.1],[179.8,51.6],
  [-176.3,52],[-172.4,52.2],[-168.6,52.1],[-165,51.8],
].map(([lon,lat],i) => [Date.UTC(2026,0,1,0,i*15),lon,lat,10800]));
export const speed = 180;
export const totalSeconds = (flight.at(-1)[0] - flight[0][0]) / (speed * 1000);

export function replayPath(rows = flight) {
  if (!Array.isArray(rows) || rows.length !== flight.length) return null;
  const run = validRun(rows);
  if (run.length !== rows.length ||
      run.at(-1)[0] - run[0][0] !== totalSeconds * speed * 1000) return null;
  return seconds => sampleAt(run, run[0][0] + seconds * speed * 1000);
}
