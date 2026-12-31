import { test } from 'node:test';
import assert from 'node:assert/strict';
import * as THREE from 'three';
import { mergeGeometries } from 'three/addons/utils/BufferGeometryUtils.js';
import { DEFAULT_LAYOUT, frameOf, gaugeColour, layoutOf, project, readings } from '../src/cockpit.js';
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

test('counts fuel, missiles and pods', () => {
  const r = recording([ship(1, 1, [0, 0, 0], { fuel: 0.1, missiles: 8, pods: [1, 2, 3] }), ship(2, 2, [0, 0, 9])]);
  const [own, other] = r.boids;
  own.stocks[1] = 0;
  own.pods[1] = [1];
  r.blasts.push({ kind: 'pod', time: 1, position: [0, 0, 0], ship: 1, pod: 3 });
  const [before, after] = [0, 1].map((time) => readings(r, own, time));
  assert.ok(Math.abs(before.fuel - 0.1) < 1e-6);
  assert.deepEqual([before.stock, after.stock], [{ left: 8, most: 8 }, { left: 0, most: 8 }]);
  assert.deepEqual(before.pods, ['towed', 'towed', 'towed']);
  assert.deepEqual(after.pods, ['towed', 'launched', 'destroyed']);
  assert.deepEqual(before.warnings, [{ text: 'Low fuel', urgent: true }]);
  assert.deepEqual(after.warnings.map((w) => w.text), ['Low fuel', 'No missiles']);
  const none = readings(r, other, 0);
  assert.deepEqual([none.fuel, none.stock, none.pods, none.warnings], [null, null, null, []]);
});

test('has a gauge for each part, by kind', () => {
  const design = { parts: ['hull', 'fuel_tank', 'hull'].map((kind) => ({
    kind, position: [0, 0, 0], extent: [1, 1, 1],
  })) };
  const r = recording([ship(1, 1, [0, 0, 0], { parts: [1, 0.4, 0] }), ship(2, 1, [0, 0, 9]), ship(3, 2, [9, 0, 0])], { design });
  const [damaged, asNew, plain] = r.boids.map((boid) => readings(r, boid, 0).damage);
  assert.deepEqual(damaged, [{ kind: 'hull', conditions: [1, 0] }, { kind: 'fuel tank', conditions: [0.4] }]);
  assert.deepEqual(asNew, [{ kind: 'hull', conditions: [1, 1] }, { kind: 'fuel tank', conditions: [1] }]);
  assert.deepEqual(plain, []); // not made from parts
  assert.deepEqual([1, 0.99, 0.5, 0.49, 0.25, 0.24, 0].map(gaugeColour),
    ['green', 'yellow', 'yellow', 'orange', 'orange', 'red', 'red']);
});

test('says how the computers are, and what they order', () => {
  const r = recording([
    ship(1, 1, [0, 0, 0], { computers: ['runs'], ordered: 3 }),
    ship(2, 1, [0, 0, 9], { computers: ['broken', 'stopped', 'runs'] }),
    ship(3, 2, [9, 0, 0], { computers: ['broken'], inert: true }),
    ship(4, 2, [9, 0, 9]),
  ]);
  const [one, three, lost, none] = r.boids.map((boid) => readings(r, boid, 0));
  assert.deepEqual([one.computer.states, one.computer.ordered.name], [['runs'], 'Viper 1']);
  assert.deepEqual(one.warnings, []);
  assert.deepEqual(three.computer, { states: ['broken', 'stopped', 'runs'], ordered: null });
  assert.deepEqual(three.warnings.map((w) => w.text), ['Computer 1 broken', 'Computer 2 stopped']);
  assert.deepEqual(lost.warnings.map((w) => w.text), ['Computer broken', 'Adrift']);
  assert.equal(none.computer, null);
});

test('sees little without sensors', () => {
  const near = ship(2, 2, [0, 0, 40]);
  const far = ship(3, 2, [0, 0, 60]);
  const r = recording([ship(1, 1, [0, 0, 0], { parts: [1, 0, 1] }), near, far]);
  const now = readings(r, r.boids[0], 0);
  assert.equal(now.range, 50);
  assert.deepEqual(now.contacts.map((c) => c.boid.id), [2]);
  assert.equal(now.warnings[0].text, 'No sensors');
});

test('compares the engine with what it can still do', () => {
  const engineAt = (time, limits) => {
    const r = parseRecording(JSON.stringify({ format: 'flock-2', obstacles: [], frames: limits.map((limit, i) => ({
      step: i, time: i, lost: 0, contacts: 0, destroyed: [], obstacles: [], boids: [{
        id: 1, team: 1, position: [0, 0, 0], velocity: [0, 0, 5], radius: 3,
        engine: 1, engine_limit: limit, forward: [0, 0, 1], up: [0, 1, 0],
      }],
    })) }));
    return readings(r, r.boids[0], time).engine;
  };
  assert.deepEqual(engineAt(0, [2, 1]), { thrust: 1, share: 0.5, lost: 0 });
  assert.deepEqual(engineAt(1, [2, 1]), { thrust: 1, share: 1, lost: 0.5 });
  assert.equal(engineAt(1, [2, 0]).lost, 1);
  // Older files do not have the limit
  assert.deepEqual(engineAt(1, [undefined, undefined]), { thrust: 1, share: 1, lost: 0 });
});

test('shows an explosion inside the ship at once', () => {
  const r = recording([ship(1, 1, [0, 0, 0]), ship(2, 1, [0, 0, 9])]);
  r.blasts.push({ kind: 'explodium', time: 0.4, position: [0, 0, 0], radius: 0.1, ship: 1, part: 3 });
  const weaponAt = (time, boid = r.boids[0]) =>
    readings(r, boid, time).damage.find(({ kind }) => kind === 'weapon').conditions;
  assert.deepEqual([weaponAt(0.3), weaponAt(0.5), weaponAt(0.5, r.boids[1])], [[1], [0], [1]]);
  assert.equal(readings(r, r.boids[0], 0.5).report.length, 1);
  assert.deepEqual(readings(r, r.boids[0], 0.5).diagram, { design: r.designs.get('gunboat'), conditions: [1, 1, 0] });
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
