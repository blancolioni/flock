import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { parseOoliteModel } from '../src/oolite.js';

const SHIPS = {
  cobra3: { faces: 1076, materials: ['Gun', 'Hull'] },
  ferdelance: { faces: 601, materials: ['Engine', 'Hull'] },
  viper: { faces: 699, materials: ['Engine', 'Hull'] },
  thargoid: { faces: 624, materials: ['Hull'] },
  missile: { faces: 190, materials: ['Hull'] },
  thargon: { faces: 157, materials: ['Hull'] },
};

for (const [name, { faces, materials }] of Object.entries(SHIPS)) {
  const file = new URL(`../src/assets/oolite/oolite_${name}.dat`, import.meta.url);
  const model = parseOoliteModel(readFileSync(file, 'utf8'));

  test(`${name}: reads every face`, () => {
    assert.equal(model.positions.length, faces * 9);
    assert.equal(model.normals.length, faces * 9);
    assert.equal(model.uvs.length, faces * 6);
    assert.deepEqual(model.groups.map((g) => g.name), materials);
    assert.equal(model.groups.reduce((sum, g) => sum + g.count, 0), faces * 3);
    for (const list of [model.positions, model.normals, model.uvs]) {
      assert.ok(list.every(Number.isFinite));
    }
  });

  test(`${name}: triangles face outwards, the way three.js expects`, () => {
    const at = (list, i) => list.slice(3 * i, 3 * i + 3);
    let outward = 0;
    for (let i = 0; i < faces * 3; i += 3) {
      const [a, b, c] = [0, 1, 2].map((k) => at(model.positions, i + k));
      const [u, v] = [b, c].map((p) => p.map((x, k) => x - a[k]));
      const normal = at(model.normals, i);
      const facing =
        (u[1] * v[2] - u[2] * v[1]) * normal[0] +
        (u[2] * v[0] - u[0] * v[2]) * normal[1] +
        (u[0] * v[1] - u[1] * v[0]) * normal[2];
      if (facing >= 0) outward++;
    }
    assert.ok(outward > faces * 0.99, `${outward} of ${faces} face outwards`);
  });
}

test('rejects other files', () => {
  assert.throws(() => parseOoliteModel('hello'), /no NVERTS/);
});
