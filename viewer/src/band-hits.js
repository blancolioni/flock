import { BACK_HEIGHT, FRONT_HEIGHT, LENGTH, WALL_PLACE, WIDTH } from './bands.js';
import { frameAt, sampleTrack } from './recording.js';

// Where shots and missiles meet the bands and walls of a ship. The simulator works out the
// damage at the hull, so this moves what you see out to the sheet that takes it. Places on a
// ship are [ahead, above, beside] from its centre in metres, with beside to the right.

const OPEN = Math.cos(Math.PI / 6); // the bow and stern, as in Flock.Ships.Face_Toward
const KEEL = 0.4; // how far missiles aim from the centre at most, compared with the length
const STEP = 0.02; // seconds
const LOOK_BACK = 3; // seconds that a missile can be inside before it explodes
const EDGE = 0.15; // how far past the edge still counts, compared with the length
const MATCH = 5; // metres between a blast and the missile that caused it

const SHEETS = {
  top: { axis: 1, side: 1 },
  bottom: { axis: 1, side: -1 },
  left: { axis: 2, side: -1, wall: 0 },
  right: { axis: 2, side: 1, wall: 1 },
};
const SLOPE = (FRONT_HEIGHT - BACK_HEIGHT) / LENGTH;

const dot = (a, b) => a[0] * b[0] + a[1] * b[1] + a[2] * b[2];
const minus = (a, b) => a.map((x, i) => x - b[i]);
const mix = (a, b, share) => a.map((x, i) => x + (b[i] - x) * share);
const unit = (a) => a.map((x) => x / (Math.hypot(...a) || 1));
const clamp = (x, most) => Math.min(Math.max(x, -most), most);

// A place in the world as a place on a ship at this time, or null if the ship is not there.
export function onShip(boid, times, time, point) {
  const state = { position: [0, 0, 0], velocity: [0, 0, 0], forward: [0, 0, 1], up: [0, 1, 0] };
  if (!sampleTrack(boid, times, time, state)) return null;
  const forward = unit(state.forward);
  const up = unit(minus(state.up, forward.map((x) => x * dot(state.up, forward))));
  const right = [
    forward[1] * up[2] - forward[2] * up[1],
    forward[2] * up[0] - forward[0] * up[2],
    forward[0] * up[1] - forward[1] * up[0],
  ];
  const offset = minus(point, state.position);
  return [dot(offset, forward), dot(offset, up), dot(offset, right)];
}

// The sheet that faces this way, or null for the open bow and stern.
export function sheetToward(direction) {
  const [ahead, above, beside] = unit(direction);
  if (Math.abs(ahead) >= OPEN) return null;
  if (Math.abs(above) > Math.abs(beside)) return above > 0 ? 'top' : 'bottom';
  return beside < 0 ? 'left' : 'right';
}

const halfHeight = (ahead, length) =>
  length * (FRONT_HEIGHT + BACK_HEIGHT) / 2 + SLOPE * ahead;

// How far a place is outside a sheet. Negative on the side of the ship.
function outside(place, sheet, length) {
  const { axis, side } = SHEETS[sheet];
  const reach = axis === 1 ? halfHeight(place[0], length) : WALL_PLACE * length;
  return side * place[axis] - reach;
}

// The nearest place on a sheet, a little way in from its edges, and which way it faces.
function nearestOn(place, sheet, length) {
  const { axis, side } = SHEETS[sheet];
  const ahead = clamp(place[0], 0.45 * LENGTH * length);
  const height = halfHeight(ahead, length);
  return axis === 1
    ? {
      place: [ahead, side * height, clamp(place[2], 0.45 * WIDTH * length)],
      normal: unit([-SLOPE, side, 0]),
    }
    : {
      place: [ahead, clamp(place[1], 0.8 * height), side * WALL_PLACE * length],
      normal: [0, 0, side],
    };
}

// Where a shot that was stopped, from one place on a ship to another, meets a sheet.
export function shotOnBand(radius, from, to) {
  const length = 2 * radius;
  const back = minus(from, to);
  const sheet = sheetToward(back) ?? sheetToward([0, back[1], back[2]]);
  const start = outside(from, sheet, length);
  const end = outside(to, sheet, length);
  const share = start > 0 && end < 0 ? start / (start - end) : 1;
  return nearestOn(mix(from, to, share), sheet, length);
}

// The missiles that explode on a band or wall. `blasts` has where and when for each of those
// blasts, as { time, boid, place, normal }, and `ends` when each of those missiles is gone, by id.
export function findBandHits({ boids, missiles, blasts, times }) {
  const found = { blasts: new Map(), ends: new Map() };
  const banded = boids.filter((boid) => boid.walls);
  if (banded.length === 0) return found;
  const state = { position: [0, 0, 0], velocity: [0, 0, 0], forward: [0, 0, 1], up: [0, 1, 0] };

  for (const blast of blasts) {
    if (blast.kind !== 'explosion') continue;
    const frame = frameAt(times, blast.time);
    const target = nearestShip(banded, times, blast);
    if (!target || !(target.boid.walls[2 * frame] >= 0)) continue; // it has no bands now
    const { boid, place } = target;
    const length = 2 * boid.radius;
    const sheet = sheetToward(minus(place, [clamp(place[0], KEEL * length), 0, 0]));
    if (!sheet) continue;
    const works = (name) => boid.walls[2 * frame + SHEETS[name].wall] !== 0;
    if (!works(sheet)) continue;
    const missile = missileOf(missiles, times, blast, found.ends, state);
    if (!missile) continue;

    // Missiles turn, so some come in through another sheet than the one that faces them now
    const others = Object.keys(SHEETS).filter((name) => name !== sheet && works(name));
    for (const name of [sheet, ...others]) {
      const hit = crossing({ boid, missile, times, blast, place, sheet: name, state });
      if (hit) {
        found.blasts.set(blast, { boid, ...hit });
        found.ends.set(missile.id, hit.time);
        break;
      }
    }
  }
  return found;
}

// Follow a missile back from where it exploded to where it came through a sheet. Null if it
// did not, but went past its edge or through the bow or stern.
function crossing({ boid, missile, times, blast, place, sheet, state }) {
  const length = 2 * boid.radius;
  let inside = place;
  let depth = outside(place, sheet, length);
  for (let i = 1; i * STEP < LOOK_BACK; i++) {
    const time = blast.time - i * STEP;
    const at = missilePlace(missile, times, time, blast, state);
    const earlier = at && onShip(boid, times, time, at);
    if (!earlier) return null;
    const out = outside(earlier, sheet, length);
    if (out > 0) {
      const share = out / (out - Math.min(depth, 0));
      const met = mix(earlier, inside, share);
      const spot = nearestOn(met, sheet, length);
      return Math.hypot(...minus(spot.place, met)) > EDGE * length
        ? null : { time: time + share * STEP, ...spot };
    }
    inside = earlier;
    depth = out;
  }
  return null;
}

function nearestShip(ships, times, { time, position }) {
  let nearest = null;
  let least = Infinity;
  for (const boid of ships) {
    const place = onShip(boid, times, time, position);
    const distance = place ? Math.hypot(...place) : Infinity;
    if (distance < Math.min(least, 1.2 * boid.radius)) {
      nearest = { boid, place };
      least = distance;
    }
  }
  return nearest;
}

// The file does not say which missile a blast was, but it was last seen in the frame before,
// on its way there.
function missileOf(missiles, times, { time, position }, taken, state) {
  let nearest = null;
  let least = MATCH;
  for (const missile of missiles) {
    const seen = times[missile.last];
    if (seen > time || times[missile.last + 1] < time - 1e-6 || taken.has(missile.id)) continue;
    sampleTrack(missile, times, seen, state);
    const distance = Math.hypot(...state.position.map(
      (x, i) => x + state.velocity[i] * (time - seen) - position[i],
    ));
    if (distance < least) {
      nearest = missile;
      least = distance;
    }
  }
  return nearest;
}

// After the last frame with the missile it flies straight to where it explodes.
function missilePlace(missile, times, time, blast, state) {
  const seen = times[missile.last];
  if (time < times[missile.first]) return null;
  sampleTrack(missile, times, Math.min(time, seen), state);
  const place = [...state.position];
  return time <= seen ? place : mix(place, blast.position, (time - seen) / (blast.time - seen));
}
