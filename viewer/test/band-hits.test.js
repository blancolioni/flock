import { test } from 'node:test';
import assert from 'node:assert/strict';
import { findBandHits, onShip, sheetToward, shotOnBand } from '../src/band-hits.js';
import { WALL_PLACE } from '../src/bands.js';
import { parseRecording } from '../src/recording.js';

const near = (actual, expected) => actual.forEach((x, i) => assert.ok(
  Math.abs(x - expected[i]) < 0.05, `${actual} is not ${expected}`,
));
const WALL = WALL_PLACE * 20; // metres from the middle of a ship with a radius of 10 m

// A ship at the origin that faces +z, so its right is -x, and a missile that comes in along x
// at 10 m/s and explodes 2 m from the middle after 2.8 seconds. The frames are a second apart.
function recording({ walls = [1, 1], from = [-30, 0, 0], way = [1, 0, 0] } = {}) {
  const at = (time) => from.map((x, i) => x + 10 * time * way[i]);
  const ship = {
    id: 1, team: 1, position: [0, 0, 0], velocity: [0, 0, 0],
    forward: [0, 0, 1], up: [0, 1, 0], radius: 10, ...(walls && { walls }),
  };
  const missile = (time) => ({
    id: 7, team: 2, position: at(time), velocity: way.map((x) => 10 * x), forward: way, up: [0, 1, 0],
  });
  const blast = { kind: 'explosion', time: 2.8, position: at(2.8), radius: 1.3 };
  return parseRecording(JSON.stringify({
    format: 'flock-2',
    obstacles: [],
    frames: [0, 1, 2, 3].map((time) => ({
      step: time, time, lost: 0, contacts: 0, obstacles: [], boids: [ship],
      missiles: time < 3 ? [missile(time)] : [], blasts: time < 3 ? [] : [blast],
    })),
  }));
}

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

test('explodes missiles on the wall that they come through', () => {
  const r = recording();
  const { blasts, ends } = findBandHits(r);
  const hit = blasts.get(r.blasts[0]);
  near(hit.place, [0, 0, WALL]);
  near([hit.time, ends.get(7)], [(30 - WALL) / 10, (30 - WALL) / 10]);
  assert.equal(hit.boid, r.boids[0]);
});

test('uses the sheet that the missile crossed, whichever faces it in the end', () => {
  // Comes down through the band in front, and ends up beside the ship
  const r = recording({ from: [-4, 29, 0], way: [0, -1, 0] });
  const hit = findBandHits(r).blasts.get(r.blasts[0]);
  near(hit.place, [0, 5.4, 4]);
  assert.ok(hit.normal[1] > 0.9);
});

test('leaves missiles alone that no band or wall stops', () => {
  for (const options of [
    { walls: null }, // no bands
    { walls: [1, 0] }, // the wall on that side is empty
    { from: [0, 0, 38], way: [0, 0, -1] }, // through the bow
  ]) {
    const { blasts, ends } = findBandHits(recording(options));
    assert.deepEqual([blasts.size, ends.size], [0, 0]);
  }
  assert.equal(findBandHits(recording({ walls: [0, 1] })).blasts.size, 1);
});
