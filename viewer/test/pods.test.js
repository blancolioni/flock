import { test } from 'node:test';
import assert from 'node:assert/strict';
import * as THREE from 'three';
import { Pods, podPlace } from '../src/pods.js';
import { parseRecording } from '../src/recording.js';

const ship = (id, more) => ({
  id, team: 1, position: [0, 0, 0], velocity: [2, 0, 0], forward: [1, 0, 0], up: [0, 1, 0],
  radius: 30, ...more,
});
const recording = (...frames) => parseRecording(JSON.stringify({
  format: 'flock-2',
  obstacles: [],
  frames: frames.map((boids, step) => ({
    step, time: step, lost: 0, contacts: 0, obstacles: [], boids,
  })),
}));
const place = () => ({
  position: new THREE.Vector3(), enlarge: 1,
  forward: new THREE.Vector3(1, 0, 0), up: new THREE.Vector3(0, 1, 0), left: new THREE.Vector3(0, 0, -1),
});
const position = (mesh, index) => {
  const matrix = new THREE.Matrix4();
  mesh.getMatrixAt(index, matrix);
  return new THREE.Vector3().setFromMatrixPosition(matrix).toArray().map(Math.round);
};

test('pods are towed two by two behind the stern', () => {
  assert.deepEqual([1, 2, 3].map((n) => podPlace(30, n)), [[-38, 0, -4], [-38, 0, 4], [-44, 0, -4]]);
});

test('draws pods on tethers, and then lets them drift', () => {
  const r = recording(
    [ship(1, { pods: [1, 2] }), ship(2)], [ship(1), ship(2)], [ship(1), ship(2)],
  );
  assert.deepEqual(r.boids.map((b) => b.pods), [[[1, 2], [], []], undefined]);
  const pods = new Pods(r);
  pods.update(0, 0, place);
  assert.deepEqual([pods.pods.count, pods.tethers.count], [2, 2]);
  assert.deepEqual(position(pods.pods, 0), [-38, 0, -4]);
  pods.update(2, 2, place);
  assert.deepEqual([pods.pods.count, pods.tethers.count], [2, 0]);
  assert.deepEqual(position(pods.pods, 0), [-36, 0, -4]); // one second at 2 m/s
  pods.update(40, 2, place);
  assert.equal(pods.pods.count, 0);
});

test('reads files that only say how many pods there are', () => {
  assert.deepEqual(recording([ship(1, { pods: 2 })], [ship(1)]).boids[0].pods, [[1, 2], []]);
});

test('pods are gone with a ship that never launched them', () => {
  const pods = new Pods(recording([ship(1, { pods: [1, 2, 3, 4] }), ship(2)], [ship(2)], [ship(2)]));
  pods.update(1, 1, () => null);
  assert.equal(pods.pods.count, 0);
});

test('pods that are launched later stay on their tethers, and broken ones do not drift', () => {
  const r = recording(
    [ship(1, { pods: [1, 2, 3] }), ship(2)], [ship(1, { pods: [1] }), ship(2)],
    [ship(1, { pods: [1] }), ship(2)],
  );
  r.blasts.push({ kind: 'pod', time: 1, position: [0, 0, 0], radius: 1, ship: 1, pod: 3 });
  const pods = new Pods(r);
  pods.update(1, 1, place);
  assert.deepEqual([pods.pods.count, pods.tethers.count], [2, 1]);
  assert.deepEqual([0, 1].map((i) => position(pods.pods, i)), [[-38, 0, -4], [-38, 0, 4]]);
});
