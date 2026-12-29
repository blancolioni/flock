import { test } from 'node:test';
import assert from 'node:assert/strict';
import * as THREE from 'three';
import { mergeGeometries } from 'three/addons/utils/BufferGeometryUtils.js';
import { DEFAULT_LAYOUT, frameOf, layoutOf, project, readings } from '../src/cockpit.js';
import { findEyes } from '../src/eyes.js';
import { parseRecording } from '../src/recording.js';

// Faces +z, so its right is -x
const ship = (id, team, position, more = {}) => ({
  id, team, position, velocity: [0, 0, 0], forward: [0, 0, 1], up: [0, 1, 0], radius: 2, energy: 1,
  ...more,
});
const parts = ['hull', 'sensors', 'weapon'].map((kind) => ({
  kind, position: [0, 0, 0], extent: [1, 1, 1],
}));
const recording = (boids, { frame = {}, design = {} } = {}) => parseRecording(JSON.stringify({
  format: 'flock-2', obstacles: [],
  teams: [{ team: 1, ship: 'gunboat' }, { team: 2, ship: 'viper' }],
  designs: [{ ship: 'gunboat', parts, ...design }],
  frames: [0, 1].map((time) => ({
    step: time, time, lost: 0, contacts: 0, obstacles: [], destroyed: [], boids, ...frame,
  })),
}));

test('projects what is in view, for each way to look', () => {
  const eyes = [1, 0, 0];
  const edge = Math.tan(Math.PI / 6);
  const top = project([11, 10 * edge, 0], eyes, 'ahead');
  assert.ok(top.ahead && Math.abs(top.y - 1) < 1e-9 && top.x === 0);
  assert.ok(project([11, 0, 2], eyes, 'ahead').x > 0); // on the right
  assert.ok(project([11, 0, 2], eyes, 'right').x < 0); // further ahead is on the left
  assert.ok(project([11, 0, -2], eyes, 'left').x > 0);
  assert.ok(project([-11, 0, 2], eyes, 'back').x < 0);
  assert.equal(project([-11, 0, 2], eyes, 'ahead').ahead, false);
});

test('uses the layout of the design, or the default', () => {
  const boids = [ship(1, 1, [0, 0, 0]), ship(2, 2, [0, 0, 9])];
  const cockpit = { top: ['scanner'] };
  const r = recording(boids, { design: { cockpit, eyes: [1, 2, 3] } });
  assert.deepEqual(layoutOf(r, r.boids[0]), cockpit);
  assert.deepEqual(r.eyes.get('gunboat'), [1, 2, 3]);
  assert.equal(layoutOf(r, r.boids[1]), DEFAULT_LAYOUT);
});

test('has the frame of the design, or one that suits the size', () => {
  const boids = [ship(1, 1, [0, 0, 0]), ship(2, 2, [0, 0, 9]), ship(3, 2, [9, 0, 0], { radius: 30 })];
  const r = recording(boids, { design: { frame: 'bridge' } });
  assert.deepEqual(r.boids.map((boid) => frameOf(r, boid)), ['bridge', 'canopy', 'bridge']);
  const free = recording([ship(1, 2, [0, 0, 0], { radius: undefined })]);
  assert.equal(frameOf(free, free.boids[0]), 'none');
});

test('reads the target, and the missiles that come for this ship only', () => {
  const r = recording([
    ship(1, 1, [0, 0, 0], { target: 2 }),
    ship(2, 2, [-30, 0, 40], { velocity: [0, 0, -5], energy: 0.5 }),
  ], {
    frame: {
      missiles: [[7, 1, 100], [8, 2, 50]].map(([id, target, z]) => ({
        id, team: 2, target, position: [0, 0, z], velocity: [0, 0, 0],
      })),
    },
  });
  const now = readings(r, r.boids[0], 0);
  assert.equal(now.target.boid.name, 'Viper 1');
  assert.deepEqual([now.target.distance, now.target.closing, now.target.strength], [50, 4, 0.5]);
  assert.deepEqual(now.target.place.map(Math.round), [40, 0, 30]);
  assert.deepEqual(now.missiles.map((m) => m.id), [7]);
  assert.deepEqual(now.warnings, [{ text: '1 missile, 100 m', urgent: true }]);
  assert.equal(now.range, 250);
});

test('sees little without sensors', () => {
  const near = ship(2, 2, [0, 0, 40]);
  const far = ship(3, 2, [0, 0, 60]);
  const r = recording([ship(1, 1, [0, 0, 0], { parts: [1, 0, 1] }), near, far]);
  const now = readings(r, r.boids[0], 0);
  assert.equal(now.range, 50);
  assert.deepEqual(now.contacts.map((c) => c.boid.id), [2]);
  assert.deepEqual(now.damage, ['sensors']);
  assert.equal(now.warnings[0].text, 'No sensors');
});

test('says why a ship is gone', () => {
  const r = recording([ship(1, 1, [0, 0, 0])]);
  r.boids[0].last = 0;
  r.destroyed[1] = [1];
  assert.equal(readings(r, r.boids[0], 0).gone, null);
  assert.equal(readings(r, r.boids[0], 1).gone, 'Destroyed');
});

test('puts the eyes on top, above everything in front', () => {
  const hull = new THREE.BoxGeometry(2, 1, 8);
  const [ahead, above, beside] = findEyes(hull).ahead;
  assert.deepEqual([ahead, beside], [2, 0]);
  assert.ok(above > 0.5 && above < 1);
  const nose = new THREE.BoxGeometry(2, 3, 8).translate(0, 0, 6); // higher, from 2 to 10
  assert.ok(findEyes(nose).ahead[1] > 1.5);

  const tail = new THREE.BoxGeometry(2, 3, 2).translate(0, 0, -3); // only matters looking back
  const { ahead: front, left, back } = findEyes(mergeGeometries([hull, tail]));
  assert.ok(front[1] < 1 && left[1] < 1 && back[1] > 1.5);
  assert.deepEqual([front[0], left[0], back[0]], [2, 2, -2]);
});
