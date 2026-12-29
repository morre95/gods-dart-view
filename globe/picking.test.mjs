import test from 'node:test';
import assert from 'node:assert/strict';
import { nearest } from './picking.mjs';

test('pick the closest projected point and prefer the active marker in an overlap', () => {
  const rows = [
    {id: 'behind', position: undefined},
    {id: 'near', position: {x: 41, y: 80}},
    {id: 'selected', position: {x: 42, y: 81}},
  ];
  rows.get = i => rows[i];
  const pick = (x, y, selected) => nearest(rows, {x,y}, selected, p => p);
  assert.equal(pick(40, 80), 'near');
  assert.equal(pick(40, 80, 'selected'), 'selected');
  assert.equal(pick(23, 80, 'selected'), 'near');
  assert.equal(pick(0, 0), undefined);
});
