import test from 'node:test';
import assert from 'node:assert/strict';
import { sampleAt, validRun, flight, totalSeconds, replayPath } from './tracks.mjs';

test('play the supplied fixes, never substitute a bundled path for a bad response', () => {
  const rows = flight.map(([time,lon,lat,h]) => [time,lon,lat-2,h]);
  const local = replayPath(rows);
  assert.equal(local(0).lat,46.5);
  assert.equal(local(20).lat,49.6);
  assert.equal(local(40).stopped,true);
  assert.equal(replayPath()(0).lat,48.5);
  assert.equal(replayPath([]),null);
  assert.equal(replayPath(rows.slice(1)),null);
  assert.equal(replayPath([...rows.slice(0,8),rows[7]]),null);
});

const east = [1000,179,50,10000];
const west = [3000,-179,52,11000];
test('interpolate by time across the short arc in both directions', () => {
  const pos = sampleAt([east,west],2000);
  assert.equal(Math.abs(pos.lon),180);
  assert.equal(pos.lat,51);
  assert.equal(pos.height,10500);
  assert.equal(sampleAt([[1000,-179,50,0],[3000,179,50,0]],1500).lon,-179.5);
  assert.equal(sampleAt([east,west],900),null);
  assert.equal(sampleAt([east,west],3100).stopped,true);
  assert.equal(sampleAt([east,west],3100).lon,-179);
});
test('ignore malformed, repeated and out-of-order positions',()=>{
  assert.deepEqual(validRun([null,east,east,[800,3,4,0],[2100], [2400,NaN,0,0],[2600,12,93,0],west]),[east,west]);
  assert.equal(sampleAt([],1),null);
});
test('a long gap stops the run instead of inventing positions',()=>{
  const run=validRun([east,west,[3600000,30,70,0]]);
  assert.equal(run.length,2);
  assert.deepEqual(sampleAt(run,3500000),{lon:-179,lat:52,height:11000,stopped:true});
});
test('fixed simulation is continuous across the date line and finite',()=>{
  assert.equal(totalSeconds,40);
  assert.equal(flight.length,9);
  for(let second=0;second<=totalSeconds;second++){
    const fix=sampleAt(flight,flight[0][0]+second*180000);
    assert.ok(Math.abs(fix.lon)>=165);
    assert.equal(fix.stopped,second===totalSeconds);
  }
});
