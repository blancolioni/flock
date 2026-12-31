// The damage report of a ship: what happens to its parts and its hull, worked out from the
// recording. Does not depend on React or three.js.
import { breaksUp } from './breakup.js';

// [one of them, all of them]. Those with one name are not counted.
const NAMES = {
  armour: ['armour'],
  band_drive: ['band drive', 'band drives'],
  cargo: ['cargo'],
  computer: ['computer', 'computers'],
  drive: ['drive', 'drives'],
  ecm: ['ECM'],
  fuel_tank: ['fuel tank', 'fuel tanks'],
  hangar: ['hangar', 'hangars'],
  jump_drive: ['jump drive', 'jump drives'],
  launcher: ['launcher', 'launchers'],
  missile_rack: ['missile rack', 'missile racks'],
  power_plant: ['power plant', 'power plants'],
  shield_generator: ['shield generator', 'shield generators'],
  weapon: ['weapon', 'weapons'],
};
const ALWAYS_MANY = { sensors: 'sensors', thrusters: 'thrusters' };

// `it` is what was hit, `It` the same at the start of a sentence, and `many` whether that is plural.
const LINES = {
  damaged: ({ it }) => `Damage to ${it}`,
  failing: ({ It, many }) => `${It} ${many ? 'are' : 'is'} close to failure`,
  broken: ({ It, many }) => `${It} ${many ? 'are' : 'is'} out of action`,
  exploded: ({ it }) => `Explosion in ${it}!`,
};
const CHAIN = 'Chain reaction!';
const ADRIFT = 'No working computers: ship adrift';
const DESTROYED = 'Ship destroyed';
const BREAK_UP = 'Structural failure: the hull breaks up';

// What to say when this share of the hull or energy is left.
const STRENGTH = {
  hull: [[0.75, 'Hull below 75%'], [0.5, 'Hull below 50%'], [0.25, 'Hull below 25%']],
  energy: [[0.5, 'Energy below 50%'], [0.25, 'Energy below 25%']],
};
const RECOVERY = 0.2; // energy has to come back by this much before the same line is worth repeating
const FAILING = 0.25;
const CHAIN_LENGTH = 3; // explosions at the same time

const shipOf = ({ ships }, boid) => boid.ship ?? ships.get(boid.team);

function describe(kind, hit, total) {
  const [one, all] = NAMES[kind] ?? [kind.replaceAll('_', ' ')];
  const many = kind in ALWAYS_MANY || (all !== undefined && hit > 1);
  const it = kind in ALWAYS_MANY ? `the ${ALWAYS_MANY[kind]}`
    : all === undefined || total === 1 ? `the ${one}`
    : hit > 1 ? `the ${all}` : `one of the ${all}`;
  return { it, It: it[0].toUpperCase() + it.slice(1), many };
}

const reports = new WeakMap();

// All messages about this boid, in order, as { time, text, level }, where level is 'damaged',
// 'failing', 'broken' or 'exploded'.
export function damageReport(recording, boid) {
  if (!reports.has(boid)) reports.set(boid, findMessages(recording, boid));
  return reports.get(boid);
}

function findMessages(recording, boid) {
  const { times, blasts, designs, destroyed } = recording;
  const design = designs.get(shipOf(recording, boid)) ?? [];
  const totals = new Map();
  for (const { kind } of design) totals.set(kind, (totals.get(kind) ?? 0) + 1);

  const messages = [];
  const say = (time, level, text) => messages.push({ time, level, text });
  // One line for all parts of a kind
  const sayParts = (time, level, indices) => {
    const kinds = new Map();
    for (const i of indices) {
      const { kind } = design[i];
      if (!kinds.has(kind)) kinds.set(kind, []);
      kinds.get(kind).push(i);
    }
    for (const [kind, parts] of kinds) {
      say(time, level, LINES[level](describe(kind, parts.length, totals.get(kind))));
    }
  };

  const explosions = new Map(); // the parts, by time
  for (const { kind, ship, part, time } of blasts) {
    if (kind !== 'explodium' || ship !== boid.id || !design[part - 1]) continue;
    if (!explosions.has(time)) explosions.set(time, []);
    explosions.get(time).push(part - 1);
  }
  const exploded = new Set([...explosions.values()].flat());
  for (const [time, parts] of explosions) {
    sayParts(time, 'exploded', parts);
    if (parts.length >= CHAIN_LENGTH) say(time, 'exploded', CHAIN);
  }

  const strengths = design.length > 0 ? STRENGTH.hull : STRENGTH.energy;
  const said = new Set();
  let before = design.map(() => 1);
  for (let frame = boid.first; frame <= boid.last; frame++) {
    const now = design.map((_, i) => boid.parts?.[frame]?.[i] ?? 1);
    // The hull has lines of its own, and a part that explodes has had its say
    const changed = design.flatMap(({ kind }, i) =>
      (kind !== 'hull' && now[i] < before[i] && !(now[i] === 0 && exploded.has(i)) ? [i] : []));
    const broken = changed.filter((i) => now[i] === 0);
    const failing = changed.filter((i) => now[i] > 0 && now[i] < FAILING && before[i] >= FAILING);
    const damaged = changed.filter((i) => now[i] >= FAILING && before[i] === 1);
    sayParts(times[frame], 'damaged', damaged);
    sayParts(times[frame], 'failing', failing);
    sayParts(times[frame], 'broken', broken);
    before = now;

    if (boid.energies) {
      const strength = boid.energies[frame];
      for (const [share] of strengths) if (strength > share + RECOVERY) said.delete(share);
      const passed = strengths.filter(([share]) => strength < share && !said.has(share));
      if (passed.length > 0 && frame > boid.first) say(times[frame], 'failing', passed.at(-1)[1]);
      for (const [share] of passed) said.add(share);
    }
    if (frame === boid.deadFrom) say(times[frame], 'broken', ADRIFT);
  }
  if (boid.last + 1 < times.length && destroyed.at(-1)?.includes(boid.id)) {
    say(times[boid.last + 1], 'exploded', breaksUp(recording, boid) ? BREAK_UP : DESTROYED);
  }
  return messages.sort((a, b) => a.time - b.time); // stable, so those at one time stay in order
}

// The last few messages until this time, oldest first. `index` is the place of each in the report.
export function latestMessages(recording, boid, time, count) {
  const messages = damageReport(recording, boid);
  let end = messages.length;
  while (end > 0 && messages[end - 1].time > time + 1e-6) end--;
  const start = Math.max(0, end - count);
  return messages.slice(start, end).map((message, i) => ({ ...message, index: start + i }));
}
