import { test } from 'node:test';
import assert from 'node:assert/strict';
import * as THREE from 'three';
import { Bands } from '../src/bands.js';

const place = () => ({
  position: new THREE.Vector3(5, 0, 0),
  enlarge: 1,
  left: new THREE.Vector3(1, 0, 0), up: new THREE.Vector3(0, 1, 0), forward: new THREE.Vector3(0, 0, 1),
});

test('draws bands only for ships that have them, while they do', () => {
  const ship = { radius: 30, walls: Float32Array.of(1, 0.5, NaN, NaN) };
  const bands = new Bands([{ radius: 1 }, ship]);
  const [top, , left, right] = bands.meshes;
  const matrix = new THREE.Matrix4();
  const colour = new THREE.Color();
  assert.equal(top.count, 1);

  bands.update(0, 0, place);
  top.getMatrixAt(0, matrix);
  assert.ok(Math.abs(matrix.getMaxScaleOnAxis() - 60) < 1e-4);
  assert.equal(new THREE.Vector3().setFromMatrixPosition(matrix).x, 5);
  left.getColorAt(0, colour);
  const full = colour.b;
  right.getColorAt(0, colour);
  assert.ok(Math.abs(colour.b - full / 2) < 1e-6); // half as strong, half as bright

  bands.update(0, 1, place);
  top.getMatrixAt(0, matrix);
  assert.equal(matrix.getMaxScaleOnAxis(), 0);
});
