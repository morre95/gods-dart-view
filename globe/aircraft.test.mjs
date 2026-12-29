import test from 'node:test';
import assert from 'node:assert/strict';
import { appearance } from './aircraft.mjs';

test('the nose points along the reported direction', () => {
  // The icon faces east. Positive rotation turns it counterclockwise.
  assert.equal(appearance(90).rotation, 0);
  assert.equal(appearance(0).rotation, Math.PI / 2);
  assert.equal(appearance(180).rotation, -Math.PI / 2);
  assert.equal(appearance(90).image, 'plane');
});

test('an unknown direction draws a dot instead of a guessed heading', () => {
  assert.equal(appearance(null).image, 'dot');
  assert.equal(appearance(null).rotation, 0);
});

test('stale and selected aircraft look different from current ones', () => {
  const current = appearance(90);
  assert.notEqual(appearance(90, true).color, current.color);
  const selected = appearance(90, true, true);
  assert.notEqual(selected.color, appearance(90, true).color);
  assert.ok(selected.size > current.size);
});
