import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync, statSync } from 'node:fs';
import { cityAllowed } from './cities.mjs';

const base = new URL('./helsinki/',import.meta.url);
const manifest = JSON.parse(readFileSync(new URL('tileset.json',base)));
test('only the credited local Helsinki subset is allowed within budget', () => {
  assert.equal(cityAllowed(manifest), true);
  assert.equal(cityAllowed({...manifest, extras:{}}),false);
  const external = structuredClone(manifest);
  external.root.children[0].content.uri = 'https://example.com/tile.b3dm';
  assert.equal(cityAllowed(external), false);
  const huge=structuredClone(manifest);
  huge.root.children.push(huge.root.children[0]);
  assert.equal(cityAllowed(huge),false);
  const bytes=manifest.root.children.reduce((sum,c)=>sum+statSync(new URL(c.content.uri,base)).size,0);
  assert.equal(bytes,manifest.extras.bytes);
  assert.equal(cityAllowed({...manifest,extras:{...manifest.extras,bytes:2097153}}),false);
});
