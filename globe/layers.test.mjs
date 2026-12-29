import test from 'node:test';
import assert from 'node:assert/strict';
import { Layer } from './layers.mjs';

test('failure releases only the failed source and emits no provider data', async () => {
  const events = [];
  let release = 0;
  let fail;
  const layer = new Layer(state => events.push(state));
  await layer.enable((ready, error) => {
    fail = error;
    ready();
    return () => release++;
  });
  fail(new Error('private response'));
  fail();
  assert.equal(release, 1);
  assert.deepEqual(events, ['loading','active','failed']);
});

test('disable races dispose late resources and ignore obsolete callbacks', async () => {
  const states = [];
  const layer = new Layer(s => states.push(s));
  let finish, outdated;
  let released = 0;
  const p = layer.enable((ready, error) => new Promise(resolve => {
    finish = () => resolve(() => released++);
    outdated = error;
  }));
  layer.disable();
  await layer.enable(ready => {ready(); return () => released++;});
  finish();
  await p;
  outdated();
  assert.equal(released, 1);
  assert.equal(states.at(-1), 'active');
  layer.disable();
  assert.equal(released, 2);
});

test('denied grant or missing resource fails without requiring a key', async () => {
  const states = [];
  await new Layer(s => states.push(s)).enable(async () => { throw Error('denied'); });
  assert.deepEqual(states,['loading','failed']);
});
