import { test } from 'node:test';
import assert from 'node:assert/strict';
import * as THREE from 'three';
import { pickBoid } from '../src/pick.js';

// Looks along -z from 100 m away, at a view of 200 by 200 pixels
const camera = new THREE.PerspectiveCamera(90, 1, 0.1, 1e4);
camera.position.z = 100;
camera.updateMatrixWorld();

// Boxes of the given sizes, at the given places
const fleet = (...ships) => {
  const mesh = new THREE.InstancedMesh(
    new THREE.BoxGeometry(1, 1, 1), new THREE.MeshBasicMaterial(), ships.length,
  );
  ships.forEach(({ at, size }, index) => mesh.setMatrixAt(
    index, new THREE.Matrix4().makeScale(size, size, size).setPosition(...at),
  ));
  return { boids: ships.map(({ name }) => name), mesh };
};
const pick = (x, y, fleets, rocks = []) =>
  pickBoid({ x, y, width: 200, height: 200, camera, fleets, rocks });

test('chooses the front ship under the pointer', () => {
  const fleets = [
    fleet({ name: 'far', at: [0, 0, -50], size: 40 }),
    fleet({ name: 'near', at: [0, 0, 0], size: 20 }),
  ];
  assert.equal(pick(100, 100, fleets), 'near');
  assert.equal(pick(109, 100, fleets), 'near'); // its edge
  assert.equal(pick(113, 100, fleets), 'far');
  assert.equal(pick(170, 30, fleets), null);
});

test('chooses the nearest ship to a near miss', () => {
  const fleets = [fleet(
    { name: 'left', at: [-6, 0, 0], size: 0.1 }, { name: 'right', at: [6, 0, 0], size: 0.1 },
  )];
  assert.equal(pick(98, 100, fleets), 'left');
  assert.equal(pick(102, 100, fleets), 'right');
  assert.equal(pick(120, 100, fleets), null);
});

test('leaves out ships that are absent, behind the camera or behind a rock', () => {
  assert.equal(pick(100, 100, [fleet({ name: 'absent', at: [0, 0, 0], size: 0 })]), null);
  assert.equal(pick(100, 100, [fleet({ name: 'behind', at: [0, 0, 150], size: 1 })]), null);
  const rocks = [{ position: new THREE.Vector3(0, 0, 50), radius: 10 }];
  for (const size of [0.1, 10]) {
    assert.equal(pick(100, 100, [fleet({ name: 'hidden', at: [0, 0, 0], size })], rocks), null);
    assert.equal(pick(100, 100, [fleet({ name: 'shown', at: [0, 0, 70], size })], rocks), 'shown');
  }
});

test('finds ships that have moved since the last time', () => {
  const moving = fleet({ name: 'ship', at: [0, 0, 0], size: 4 });
  assert.equal(pick(100, 100, [moving]), 'ship');
  moving.mesh.setMatrixAt(0, new THREE.Matrix4().makeScale(4, 4, 4).setPosition(60, 0, 0));
  assert.equal(pick(161, 100, [moving]), 'ship');
  assert.equal(pick(100, 100, [moving]), null);
});
