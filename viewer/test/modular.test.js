import { test } from 'node:test';
import assert from 'node:assert/strict';
import { buildModularShip, designName } from '../src/modular.js';

const parts = [
  { kind: 'hull', position: [0, 0, 0], extent: [2, 0.5, 1] },
  { kind: 'drive', position: [-2, 0, 0.5], extent: [0.5, 0.2, 0.2] },
  { kind: 'something_new', position: [0, 1, 0], extent: [0.1, 0.1, 0.1] },
];

test('builds one shape from all parts, with forward along +z', () => {
  const { geometry } = buildModularShip(parts);
  geometry.computeBoundingBox();
  const { min, max } = geometry.boundingBox;
  assert.ok(Math.abs(max.z - 2) < 1e-6 && Math.abs(min.z + 2.5) < 1e-6);
  assert.ok(Math.abs(max.y - 1.1) < 1e-6);
  assert.equal(
    geometry.getAttribute('color').count, geometry.getAttribute('position').count,
  );
});

test('finds its furthest corner and its nozzles', () => {
  const { reach, exhausts } = buildModularShip(parts);
  assert.ok(Math.abs(reach - Math.hypot(2.5, 0.2, 0.7)) < 1e-9);
  assert.deepEqual(exhausts.map((e) => e.part), [1]);
  assert.deepEqual(exhausts.map((e) => e.position), [[-0.5, 0, -2.5]]); // right is -x
});

test('makes a readable name of any design', () => {
  assert.equal(designName('gunboat'), 'Gunboat');
  assert.equal(designName('type_7_patrol_boat'), 'Type 7 patrol boat');
});
