import { BACK_HEIGHT, FRONT_HEIGHT, LENGTH, WALL_PLACE, WIDTH } from './bands.js';
import { wreckAt } from './breakup.js';
import { sampleTrack } from './recording.js';

// Where shots and missiles meet the bands and walls of a ship. Missiles explode there, but the
// simulator follows shots to the hull, so this moves those out to the sheet that takes them.
// Places on a ship are [ahead, above, beside] from its centre in metres, with beside to the right.

const OPEN = Math.cos(Math.PI / 6); // the bow and stern, as in Flock.Ships.Face_Toward

const SHEETS = {
  top: { axis: 1, side: 1 },
  bottom: { axis: 1, side: -1 },
  left: { axis: 2, side: -1 },
  right: { axis: 2, side: 1 },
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

// Where a missile that a band or wall of this ship stopped meets it, as for a shot. Null if the
// ship is not there.
export function blastOnBand(boid, times, { time, position }) {
  const place = onShip(boid, times, time, position);
  if (!place) return null;
  const length = 2 * boid.radius;
  const distance = (sheet) => Math.abs(outside(place, sheet, length));
  const sheet = Object.keys(SHEETS).reduce((a, b) => (distance(b) < distance(a) ? b : a));
  return nearestOn(place, sheet, length);
}

// Where the middle of a part of a ship is at this time, or null if there is no ship and no
// wreck. The parts are counted from 1.
export function partPosition(recording, boid, part, time) {
  const { designs, ships, times } = recording;
  const place = designs.get(boid.ship ?? ships.get(boid.team))?.[part - 1]?.position;
  const state = { position: [0, 0, 0], velocity: [0, 0, 0], forward: [0, 0, 1], up: [0, 1, 0], thrust: 0, alarm: 0 };
  if (!place) return null;
  if (!sampleTrack(boid, times, time, state)) {
    const wreck = wreckAt(recording, boid, time);
    if (!wreck) return null;
    Object.assign(state, wreck);
  }
  const { position, forward: f, up: u } = state;
  const right = [f[1] * u[2] - f[2] * u[1], f[2] * u[0] - f[0] * u[2], f[0] * u[1] - f[1] * u[0]];
  return position.map((x, i) => x + place[0] * f[i] + place[1] * u[i] + place[2] * right[i]);
}
