import { sampleTrack } from './recording.js';

// How a ship made from parts breaks up when its hull gives way. Its pieces drift apart, and
// keep the speed of the ship.

const WRECK_TIME = 20; // seconds that the pieces can still be seen
const SHRINK_TIME = 3; // at the end of that
const SECTIONS = 3; // that a hull or its armour breaks into, from stern to bow
const DRIFT = [0.12, 0.35]; // speed of a piece each second, compared with the size of the ship
const SPIN = [0.2, 1]; // radians per second
const SCATTER = 0.5; // how much chance there is in the direction of a piece

const designOf = ({ designs, ships }, boid) => designs.get(boid.ship ?? ships.get(boid.team));

// Whether this ship breaks up at some time. Those without parts explode instead.
export function breaksUp(recording, boid) {
  const { times, destroyed, aboard } = recording;
  return Boolean(designOf(recording, boid)) && boid.last + 1 < times.length
    && Boolean(destroyed.at(-1)?.includes(boid.id)) && !aboard[boid.last + 1]?.includes(boid.id);
}

// Where the middle of the wreck is at this time, which way the ship pointed when it broke up,
// the age of the wreck, and the size of its pieces: 1 until they shrink to 0 at the end. Null
// if there is no wreck yet.
export function wreckAt(recording, boid, time) {
  const { times } = recording;
  if (!breaksUp(recording, boid)) return null;
  const age = time - times[boid.last + 1];
  if (age < 0) return null;
  const state = { position: [0, 0, 0], velocity: [0, 0, 0], forward: [0, 0, 1], up: [0, 1, 0] };
  sampleTrack(boid, times, time, state); // stops where the ship was last seen
  const since = time - times[boid.last];
  return {
    ...state,
    position: state.position.map((x, i) => x + state.velocity[i] * since),
    age,
    size: Math.min(1, Math.max(0, (WRECK_TIME - age) / SHRINK_TIME)),
  };
}

// The pieces that a design breaks into, as { part, from, to }: the index of the part, and
// which piece of it, from -1 at its stern to 1 at its bow.
export const piecesOf = (design) => design.flatMap(({ kind }, part) => {
  const count = kind === 'hull' || kind === 'armour' ? SECTIONS : 1;
  return Array.from({ length: count }, (_, i) => (
    { part, from: (2 * i) / count - 1, to: (2 * (i + 1)) / count - 1 }));
});

// Looks like chance, but is always the same for the same numbers. From 0 to 1.
function chance(...numbers) {
  const x = Math.sin(numbers.reduce((sum, n, i) => sum + n * [12.9898, 78.233, 37.719][i], 1)) * 43758.5453;
  return x - Math.floor(x);
}
const between = ([low, high], share) => low + (high - low) * share;

// How piece `index` moves away from a place [forward, up, right] in a ship of this size: its
// drift each second, the axis that it turns around, and how fast.
export function motionOf(id, index, place, size) {
  const random = (n) => chance(id, index, n);
  const unit = (vector) => {
    const length = Math.hypot(...vector) || 1;
    return vector.map((x) => x / length);
  };
  const outward = unit(place.map((x, i) => x / size + SCATTER * (random(i) - 0.5)));
  return {
    drift: outward.map((x) => x * size * between(DRIFT, random(3))),
    axis: unit([4, 5, 6].map((n) => random(n) - 0.5)),
    spin: between(SPIN, random(7)),
  };
}
