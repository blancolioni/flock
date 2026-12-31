import { test } from 'node:test';
import assert from 'node:assert/strict';
import { partPosition } from '../src/band-hits.js';
import { breaksUp, motionOf, piecesOf, wreckAt } from '../src/breakup.js';
import { findExplosions, parseRecording } from '../src/recording.js';
import { damageReport } from '../src/report.js';

// Ship 1 is made from parts and ship 2 is not. Both fly along x, and are gone after 2 seconds.
const record = (extra = {}) => {
  const boid = (id, x) => ({
    id, team: id, position: [x, 0, 0], velocity: [3, 0, 0], forward: [1, 0, 0], up: [0, 1, 0],
    radius: 2, energy: 1,
  });
  const part = (kind, position) => ({ kind, position, extent: [1, 1, 1] });
  return parseRecording(JSON.stringify({
    format: 'flock-2', obstacles: [], teams: [{ team: 1, ship: 'scout' }, { team: 2, ship: 'viper' }],
    designs: [{ ship: 'scout', parts: [part('hull', [0, 0, 0]), part('drive', [-1, 0, 0])] }],
    frames: [[boid(1, 0), boid(2, 50)], [boid(1, 3), boid(2, 53)], []].map((boids, time) => ({
      step: time, time, lost: 0, contacts: 0, obstacles: [], boids,
      destroyed: boids.length ? [] : [1, 2], ...(boids.length ? {} : extra),
    })),
  }));
};

test('ships made from parts break up, and others explode', () => {
  const r = record();
  assert.deepEqual(r.boids.map((boid) => breaksUp(r, boid)), [true, false]);
  assert.deepEqual(findExplosions(r).map(({ position }) => position), [[56, 0, 0]]);
  assert.match(damageReport(r, r.boids[0]).at(-1).text, /Structural failure/);
  assert.match(damageReport(r, r.boids[1]).at(-1).text, /Ship destroyed/);
});

test('ships that are lost in another way do not break up', () => {
  const r = record({ destroyed: [] });
  assert.equal(breaksUp(r, r.boids[0]), false);
});

test('a wreck keeps the speed of the ship, and shrinks away at the end', () => {
  const r = record();
  const at = (time) => wreckAt(r, r.boids[0], time);
  assert.equal(at(1.9), null);
  assert.deepEqual([at(2), at(4)].map(({ position }) => position[0]), [6, 12]);
  assert.deepEqual([at(2), at(4)].map(({ age, size }) => [age, size]), [[0, 1], [2, 1]]);
  assert.ok(at(21).size > 0 && at(21).size < 1);
  assert.equal(at(60).size, 0);
  assert.equal(wreckAt(r, r.boids[1], 4), null);
});

test('an explosion in a part stays with the wreck', () => {
  const r = record();
  assert.deepEqual(partPosition(r, r.boids[0], 2, 1), [2, 0, 0]);
  assert.deepEqual(partPosition(r, r.boids[0], 2, 3), [8, 0, 0]);
});

test('a hull breaks into sections that fit together, and other parts stay whole', () => {
  const pieces = piecesOf([{ kind: 'hull' }, { kind: 'drive' }]);
  assert.deepEqual(pieces.map(({ part }) => part), [0, 0, 0, 1]);
  assert.deepEqual([pieces[0].from, pieces[2].to], [-1, 1]);
  assert.equal(pieces[0].to, pieces[1].from);
  assert.deepEqual(pieces[3], { part: 1, from: -1, to: 1 });
});

test('pieces drift away from the middle, always in the same way', () => {
  for (let index = 0; index < 50; index++) {
    const bow = motionOf(7, index, [2, 0, 0], 2);
    assert.deepEqual(motionOf(7, index, [2, 0, 0], 2), bow);
    assert.ok(bow.drift[0] > 0 && Math.hypot(...bow.drift) < 1);
    assert.ok(Math.abs(Math.hypot(...bow.axis) - 1) < 1e-9);
  }
  assert.notDeepEqual(motionOf(7, 1, [2, 0, 0], 2), motionOf(8, 1, [2, 0, 0], 2));
});
