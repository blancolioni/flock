import { onShip } from './band-hits.js';
import { frameAt, isLarge, sampleTrack, strengthName } from './recording.js';
import { latestMessages } from './report.js';

// What a pilot sees around the view, worked out from the recording. Places on a ship are
// [ahead, above, beside] in metres, with beside to the right.

export const COCKPIT_FOV = 60; // degrees from the bottom of the view to the top

// For ships whose design does not say what goes where. The names are those in design files,
// but with underscores. Components that a ship has nothing to show on are left out.
export const DEFAULT_LAYOUT = {
  top_left: ['target', 'computer'],
  top: ['warnings'],
  top_right: ['damage', 'diagram'],
  left: ['report'],
  centre: ['crosshair', 'markers'],
  bottom_left: ['speed', 'engine', 'fuel'],
  bottom: ['scanner'],
  bottom_right: ['hull', 'shields', 'walls', 'missiles', 'pods'],
};

// The ways a pilot can look, and what is to the right then.
export const LOOKS = {
  ahead: { towards: [1, 0, 0], right: [0, 0, 1] },
  left: { towards: [0, 0, -1], right: [1, 0, 0] },
  right: { towards: [0, 0, 1], right: [-1, 0, 0] },
  back: { towards: [-1, 0, 0], right: [0, 0, -1] },
};

const RANGES = [250, 500, 1000, 2500, 5000, 10000, 25000, 50000, 100000]; // metres
const NAKED_EYE = 50; // metres that a pilot sees without sensors, as in Flock.Builds.Modular
const LITTLE_FUEL = 0.2; // the share with which a fighter goes back, as in Flock.Worlds.Launching
const MOST_CONTACTS = 150; // on the scanner
const REPORT_LINES = 7;

const dot = (a, b) => a[0] * b[0] + a[1] * b[1] + a[2] * b[2];
const minus = (a, b) => a.map((x, i) => x - b[i]);
const shipOf = ({ ships }, boid) => boid.ship ?? ships.get(boid.team);

export const layoutOf = (recording, boid) =>
  recording.cockpits.get(shipOf(recording, boid)) ?? DEFAULT_LAYOUT;

// What holds the windows: 'canopy', 'bridge' or 'none'. Boids without a ship have no cockpit.
export const frameOf = (recording, boid) => recording.windows.get(shipOf(recording, boid))
  ?? (isLarge(boid) ? 'bridge' : boid.radius ? 'canopy' : 'none');

// Where a place on the ship appears in the view, as { x, y } from its centre with y upwards,
// where 1 is the top edge. `ahead` is false for what is behind the pilot. Then x and y only say
// which way to turn.
export function project(place, eyes, look) {
  const { towards, right } = LOOKS[look];
  const from = minus(place, eyes);
  const depth = dot(from, towards);
  const x = dot(from, right);
  const y = from[1];
  if (depth <= 0) return { x, y, ahead: false };
  const scale = depth * Math.tan((COCKPIT_FOV / 2) * (Math.PI / 180));
  return { x: x / scale, y: y / scale, ahead: true };
}

// Why there is nothing to see, or null while the ship flies.
function absence({ aboard, arrived, escaped, caught, destroyed }, boid, frame) {
  if (frame < boid.first) return 'Not launched yet';
  if (aboard[frame].includes(boid.id)) return 'In the hangar';
  if (frame <= boid.last) return null;
  if (arrived.at(-1)?.includes(boid.id)) return 'Arrived';
  if (escaped.at(-1)?.includes(boid.id)) return 'Escaped';
  if (caught.at(-1)?.includes(boid.id)) return 'Caught';
  return destroyed.at(-1)?.includes(boid.id) ? 'Destroyed' : 'Crashed';
}

const newState = () => ({
  position: [0, 0, 0], velocity: [0, 0, 0], forward: [0, 0, 1], up: [0, 1, 0], thrust: 0, alarm: 0,
});

// Everything that the components show at this time.
export function readings(recording, boid, time) {
  const { times, boids, missiles } = recording;
  const frame = frameAt(times, time);
  const gone = absence(recording, boid, frame);
  const report = latestMessages(recording, boid, time, REPORT_LINES);
  if (gone) return { gone, report, contacts: [], missiles: [], damage: [], diagram: null, warnings: [{ text: gone }] };

  const own = newState();
  sampleTrack(boid, times, time, own);
  const targetId = boid.targets?.[frame];

  const contacts = [];
  const state = newState();
  for (const other of boids) {
    if (other === boid || frame < other.first || frame > other.last
      || !sampleTrack(other, times, time, state)) continue;
    const offset = minus(state.position, own.position);
    const distance = Math.hypot(...offset);
    contacts.push({
      boid: other, distance, position: [...state.position],
      closing: distance > 0 ? -dot(minus(state.velocity, own.velocity), offset) / distance : 0,
      isTarget: other.id === targetId,
      isEnemy: other.team !== boid.team,
    });
  }
  contacts.sort((a, b) => a.distance - b.distance);

  const incoming = missiles.filter((missile) => missile.target === boid.id
    && sampleTrack(missile, times, time, state)).map((missile) => {
    sampleTrack(missile, times, time, state);
    const position = [...state.position];
    return { id: missile.id, position, distance: Math.hypot(...minus(position, own.position)) };
  }).sort((a, b) => a.distance - b.distance);

  const blind = isBlind(recording, boid, frame);
  const nearest = contacts.find((c) => c.isTarget) ?? contacts.find((c) => c.isEnemy) ?? contacts[0];
  const range = blind ? NAKED_EYE
    : RANGES.find((r) => r >= 1.1 * (nearest?.distance ?? 0)) ?? RANGES.at(-1);
  const place = (item) => ({ ...item, place: onShip(boid, times, time, item.position) });
  const target = contacts.find((c) => c.isTarget);
  const walls = boid.walls && [boid.walls[2 * frame], boid.walls[2 * frame + 1]];
  const hasBands = walls && !Number.isNaN(walls[0]);
  const hull = boid.energies?.[frame];
  const fuel = boid.fuels?.[frame];
  const stock = boid.stocks && { left: boid.stocks[frame], most: mostOf(boid.stocks) };

  const design = recording.designs.get(shipOf(recording, boid));
  const conditions = design && conditionsOf(recording, boid, design, frame, time);

  const warnings = [];
  if (incoming.length > 0) {
    warnings.push({
      text: `${incoming.length} ${incoming.length === 1 ? 'missile' : 'missiles'}, ${distanceText(incoming[0].distance)}`,
      urgent: true,
    });
  }
  if (hull !== undefined && hull < 0.25) {
    warnings.push({ text: `Low ${strengthName(recording, boid).toLowerCase()}`, urgent: true });
  }
  if (fuel < LITTLE_FUEL) warnings.push({ text: fuel > 0 ? 'Low fuel' : 'No fuel', urgent: true });
  if (walls && !hasBands) warnings.push({ text: 'No bands', urgent: true });
  if (blind) warnings.push({ text: 'No sensors', urgent: true });
  const computers = boid.computers?.[frame];
  computers?.forEach((state, i) => {
    if (state === 'runs') return;
    warnings.push({ text: `Computer ${computers.length > 1 ? `${i + 1} ` : ''}${state}`, urgent: true });
  });
  if (frame >= (boid.deadFrom ?? Infinity)) warnings.push({ text: 'Adrift', urgent: true });
  if (boid.hiding?.has(frame)) warnings.push({ text: 'Behind a band' });
  if (stock?.left === 0) warnings.push({ text: 'No missiles' });
  if (own.alarm > 0.3) warnings.push({ text: 'Alarmed' });

  return {
    gone: null,
    report,
    speed: Math.hypot(...own.velocity),
    engine: engineOf(boid, frame, own.thrust),
    hull: hull === undefined ? null : { name: strengthName(recording, boid), value: hull },
    shields: boid.shields ? [boid.shields[2 * frame], boid.shields[2 * frame + 1]] : null,
    walls: hasBands ? walls : null,
    fuel: fuel ?? null,
    stock: stock ?? null,
    pods: boid.pods ? podStates(recording, boid, frame) : null,
    target: target && { ...place(target), strength: target.boid.energies?.[frame] },
    computer: computers
      ? { states: computers, ordered: boids.find(({ id }) => id === boid.ordered?.[frame]) ?? null } : null,
    range,
    contacts: contacts.filter((c) => c.distance <= range).slice(0, MOST_CONTACTS).map(place),
    missiles: incoming.map(place),
    damage: design ? partsByKind(design, conditions) : [],
    diagram: design ? { design, conditions } : null,
    warnings,
  };
}

// The condition of each part of a ship that is made from them, from 0 to 1.
export function conditionsOf({ blasts }, boid, design, frame, time) {
  // The file only has conditions in each frame, but says exactly when a part exploded
  const exploded = new Set(blasts
    .filter((blast) => blast.kind === 'explodium' && blast.ship === boid.id && blast.time <= time)
    .map(({ part }) => part - 1));
  // It leaves them out if all are as new
  return design.map((_, i) => (exploded.has(i) ? 0 : boid.parts?.[frame]?.[i] ?? 1));
}

// The same for each kind of part, such as { kind: 'fuel tank', conditions: [1, 0.4] }, in the order
// of the design.
function partsByKind(design, conditions) {
  const kinds = new Map();
  design.forEach(({ kind }, i) => {
    if (!kinds.has(kind)) kinds.set(kind, []);
    kinds.get(kind).push(conditions[i]);
  });
  return [...kinds].map(([kind, all]) => ({ kind: kind.replaceAll('_', ' '), conditions: all }));
}

// The colour of the gauge of a part: only green if it is as good as new.
export const gaugeColour = (condition) =>
  (condition >= 1 ? 'green' : condition >= 0.5 ? 'yellow' : condition >= 0.25 ? 'orange' : 'red');

// Whether all the sensors of a ship that is made from parts are broken.
function isBlind(recording, boid, frame) {
  const design = recording.designs.get(shipOf(recording, boid));
  const conditions = boid.parts?.[frame];
  if (!design || !conditions) return false;
  const sensors = design.flatMap(({ kind }, i) => (kind === 'sensors' ? [conditions[i]] : []));
  return sensors.length > 0 && sensors.every((condition) => condition === 0);
}

// What became of each pod that the ship had at first: 'towed', 'launched' or 'destroyed'.
function podStates({ blasts, times }, boid, frame) {
  const broken = new Set(
    blasts.filter(({ kind, ship, time }) => kind === 'pod' && ship === boid.id && time <= times[frame] + 1e-6)
      .map(({ pod }) => pod),
  );
  return boid.pods[boid.first].map((number) => (
    boid.pods[frame].includes(number) ? 'towed' : broken.has(number) ? 'destroyed' : 'launched'
  ));
}

// How hard the engine pushes compared with what it can do now, and the share of what it could do at
// first that is gone. Older files do not say, so there it is compared with the most that it ever does.
function engineOf({ limits, thrusts, first }, frame, thrust) {
  const limit = limits ? limits[frame] : mostOf(thrusts);
  return {
    thrust,
    share: Math.min(thrust / (limit || 1), 1),
    lost: limits?.[first] > 0 ? Math.max(1 - limit / limits[first], 0) : 0,
  };
}

const most = new WeakMap();
function mostOf(values = []) {
  if (!most.has(values)) most.set(values, values.reduce((a, b) => Math.max(a, b), 0));
  return most.get(values);
}

export const distanceText = (metres) =>
  (metres < 1000 ? `${Math.round(metres)} m` : `${(metres / 1000).toFixed(1)} km`);
