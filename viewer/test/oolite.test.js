import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { parseOoliteModel } from '../src/oolite.js';

const cobra = parseOoliteModel(
  readFileSync(new URL('../src/assets/oolite/oolite_cobra3.dat', import.meta.url), 'utf8'),
);

test('reads every face of the Cobra', () => {
  assert.equal(cobra.positions.length, 1076 * 9);
  assert.equal(cobra.normals.length, 1076 * 9);
  assert.equal(cobra.uvs.length, 1076 * 6);
  assert.deepEqual(cobra.groups.map((g) => g.name), ['Gun', 'Hull']);
  assert.equal(cobra.groups[0].count + cobra.groups[1].count, 1076 * 3);
  for (const list of [cobra.positions, cobra.normals, cobra.uvs]) {
    assert.ok(list.every(Number.isFinite));
  }
});

test('triangles face outwards, the way three.js expects', () => {
  const at = (list, i) => list.slice(3 * i, 3 * i + 3);
  let outward = 0;
  for (let i = 0; i < 1076 * 3; i += 3) {
    const [a, b, c] = [0, 1, 2].map((k) => at(cobra.positions, i + k));
    const [u, v] = [b, c].map((p) => p.map((x, k) => x - a[k]));
    const normal = at(cobra.normals, i);
    const facing =
      (u[1] * v[2] - u[2] * v[1]) * normal[0] +
      (u[2] * v[0] - u[0] * v[2]) * normal[1] +
      (u[0] * v[1] - u[1] * v[0]) * normal[2];
    if (facing >= 0) outward++;
  }
  assert.ok(outward > 1076 * 0.99, `${outward} of 1076 face outwards`);
});

test('rejects other files', () => {
  assert.throws(() => parseOoliteModel('hello'), /no NVERTS/);
});
