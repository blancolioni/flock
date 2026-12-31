import { test } from 'node:test';
import assert from 'node:assert/strict';
import { blastOnBand, onShip, partPosition, sheetToward, shotOnBand } from '../src/band-hits.js';
import { WALL_PLACE } from '../src/bands.js';
import { parseRecording } from '../src/recording.js';

const near = (actual, expected) => actual.forEach((x, i) => assert.ok(
  Math.abs(x - expected[i]) < 0.05, `${actual} is not ${expected}`,
));
const WALL = WALL_PLACE * 20; // metres from the middle of a ship with a radius of 10 m

// A ship at the origin that faces +z, so its right is -x. It can be gone after the first frame.
const recording = ({ gone = false } = {}) => parseRecording(JSON.stringify({
  format: 'flock-2',
  obstacles: [],
  frames: [0, 1].map((time) => ({
    step: time, time, lost: 0, contacts: 0, obstacles: [],
    boids: gone && time > 0 ? [] : [{
      id: 1, team: 1, position: [0, 0, 0], velocity: [0, 0, 0],
      forward: [0, 0, 1], up: [0, 1, 0], radius: 10, walls: [1, 1],
    }],
  })),
}));

test('knows which sheet faces a direction', () => {
  assert.equal(sheetToward([1, 0.3, 0]), null);
  assert.equal(sheetToward([-1, 0, 0.3]), null);
  assert.equal(sheetToward([0.5, 1, 0.5]), 'top');
  assert.equal(sheetToward([0, -1, 0.5]), 'bottom');
  assert.equal(sheetToward([0, 0.5, -1]), 'left');
  assert.equal(sheetToward([0, 0.5, 1]), 'right');
});

test('finds places on a ship', () => {
  const r = recording();
  near(onShip(r.boids[0], r.times, 1, [-3, 2, 1]), [1, 2, 3]);
});

test('stops shots at the sheet they meet', () => {
  const side = shotOnBand(10, [0, 0, 100], [0, 0, 2]);
  near(side.place, [0, 0, WALL]);
  near(side.normal, [0, 0, 1]);
  const top = shotOnBand(10, [0, 100, 0], [0, 2, 0]);
  near(top.place, [0, 5.4, 0]);
  assert.ok(top.normal[1] > 0.9);
});

test('finds the sheet that a missile exploded on', () => {
  const r = recording();
  const at = (position) => blastOnBand(r.boids[0], r.times, { time: 0.5, position });
  near(at([-WALL, 1, 3]).place, [3, 1, WALL]);
  near(at([-WALL, 1, 3]).normal, [0, 0, 1]);
  near(at([WALL, 1, 3]).normal, [0, 0, -1]);
  near(at([8, 5.4, 0]).place, [0, 5.4, -8]); // past the wall, but on the band
  assert.ok(at([0, -5.4, 0]).normal[1] < -0.9);
  const lost = recording({ gone: true });
  assert.equal(blastOnBand(lost.boids[0], lost.times, { time: 1, position: [0, 5, 0] }), null);
});

test('finds where a part is while the ship flies on', () => {
  const at = (time, z) => ({
    step: time, time, lost: 0, contacts: 0, obstacles: [], destroyed: [],
    boids: [{ id: 1, team: 1, position: [0, 0, z], velocity: [0, 0, 5], forward: [0, 0, 1], up: [0, 1, 0], radius: 2 }],
  });
  const r = parseRecording(JSON.stringify({
    format: 'flock-2', obstacles: [], teams: [{ team: 1, ship: 'gunboat' }],
    designs: [{ ship: 'gunboat', parts: [{ kind: 'drive', position: [3, 2, 1], extent: [1, 1, 1] }] }],
    frames: [at(0, 0), at(1, 5)],
  }));
  // Ahead is +z and right is -x
  assert.deepEqual(partPosition(r, r.boids[0], 1, 0).map(Math.round), [-1, 2, 3]);
  assert.deepEqual(partPosition(r, r.boids[0], 1, 1).map(Math.round), [-1, 2, 8]);
  assert.equal(partPosition(r, r.boids[0], 2, 0), null);
});
