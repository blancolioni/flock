import { test } from 'node:test';
import assert from 'node:assert/strict';
import { buildModularShip } from '../src/modular.js';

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

// The least and the most of what part 1 takes up, as { x, y, z }.
function boundsOf(parts) {
  const { geometry } = buildModularShip(parts);
  const at = geometry.getAttribute('position');
  const part = geometry.getAttribute('part');
  const mine = Array.from({ length: at.count }, (_, i) => i).filter((i) => part.getX(i) === 1);
  const range = (get) => [Math.min(...mine.map(get)), Math.max(...mine.map(get))];
  return { x: range((i) => at.getX(i)), y: range((i) => at.getY(i)), z: range((i) => at.getZ(i)) };
}
const isNear = (a, b) => assert.ok(Math.abs(a - b) < 1e-6, `${a} is not ${b}`);
const weapon = (position) => [parts[0], { kind: 'weapon', position, extent: [0.2, 0.2, 0.2] }];

test('turrets are domes on the side of the hull that they stand on', () => {
  const top = boundsOf(weapon([0, 0.7, 0])).y;
  isNear(top[0], 0.3); // the base goes into the hull, which ends at 0.5
  isNear(top[1], 0.7);
  isNear(boundsOf(weapon([0, -0.7, 0])).y[0], -0.7);
  isNear(boundsOf(weapon([0, 0, 1.2])).x[0], -1.2); // right is -x
  isNear(boundsOf(weapon([-2.2, 0, 0])).z[0], -2.2);
});

test('turrets stand on the hull where it is narrower, towards the nose', () => {
  const top = boundsOf(weapon([1, 0.7, 0])).y; // the hull ends at 0.4375 here
  isNear(top[0], 0.2375);
  isNear(top[1], 0.6375);
  isNear(boundsOf(weapon([1, 0, 1.2])).x[0], -1.05); // and at 0.85 here
});

test('a turret that is sunk into the hull sticks out as far as before', () => {
  isNear(boundsOf(weapon([0, 0.55, 0])).y[1], 0.7);
  isNear(boundsOf(weapon([0, 0.6, 0])).y[1], 0.7);
});

test('guns inside the hull, or at its nose, are not domes', () => {
  const [low, high] = boundsOf(weapon([2, 0, 0])).y;
  isNear(high, 0.2);
  isNear(low, -0.2);
});
