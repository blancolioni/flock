// Reads the JSON written by flock-driver into compact arrays, and works out
// where everything is at any time. Does not depend on React or three.js.

import { nameShips } from './names.js';

// The simulator counts smaller ships as spheres, and larger ones have a length and sides.
export const isLarge = (boid) => boid.radius > 6;

const FORMAT = 'flock-2';
const STRIDE = 6; // position x, y, z, velocity x, y, z

export function parseRecording(text) {
  let data;
  try {
    data = JSON.parse(text);
  } catch {
    throw new Error('This is not a valid JSON file.');
  }
  if (data?.format !== FORMAT) {
    throw new Error(
      `Expected a "${FORMAT}" file, but found "${data?.format ?? 'no format'}".`,
    );
  }
  const frames = data.frames;
  if (!Array.isArray(frames) || frames.length === 0) {
    throw new Error('This file has no frames.');
  }

  const times = Float64Array.from(frames, (frame) => frame.time);
  const boids = buildTracks(frames, 'boids');
  const obstacles = buildTracks(frames, 'obstacles');
  const missiles = buildTracks(frames.map((f) => ({ missiles: f.missiles ?? [] })), 'missiles');

  const missileById = new Map(
    frames.flatMap((f) => f.missiles ?? []).map((m) => [m.id, m]),
  );

  const teamOf = new Map();
  const radiusOf = new Map();
  const shipOf = new Map();
  for (const frame of frames) {
    for (const boid of frame.boids) {
      teamOf.set(boid.id, boid.team);
      radiusOf.set(boid.id, boid.radius);
      if (boid.ship) shipOf.set(boid.id, boid.ship);
    }
  }
  const properties = new Map(data.obstacles.map((o) => [o.id, o]));

  const bodies = obstacles.map((track) => ({
    ...track,
    radius: properties.get(track.id).radius,
    mu: properties.get(track.id).mu,
    atmosphere: properties.get(track.id).atmosphere,
  }));

  // Which ship each team flies, if the file says so
  const ships = new Map((data.teams ?? []).map((t) => [t.team, t.ship]));
  const launched = new Set(shipOf.keys()); // thargons, and the fighters of a carrier
  // A team can have ships of several designs
  for (const { id, ship } of (data.teams ?? []).flatMap((t) => t.others ?? [])) {
    if (!shipOf.has(id)) shipOf.set(id, ship);
  }
  const names = nameShips(
    boids.map(({ id }) => shipOf.get(id) ?? ships.get(teamOf.get(id))),
  );

  const recording = {
    times,
    steps: frames.map((frame, i) => frame.step ?? i), // of the simulator
    // Files written before goals were added do not have this field. Fighters only have
    // a waypoint to patrol around, so in a battle only a haven is worth seeing.
    goals: frames.map((frame) =>
      (frame.goals ?? []).filter((goal) => !frame.destroyed || goal.haven)),
    boids: boids.map((track, index) => ({
      ...track,
      name: names[index],
      ship: shipOf.get(track.id), // only if it differs from the first of its team
      launched: launched.has(track.id),
      team: teamOf.get(track.id),
      radius: radiusOf.get(track.id), // only ships have one
      ups: track.ups ?? findUps(track),
      thrusts: track.engines
        ?? (track.forwards
          ? findEngineThrusts(track, times)
          : findThrusts(track, times, bodies)),
    })),
    obstacles: bodies,
    lost: frames.map((frame) => frame.lost),
    contacts: frames.map((frame) => frame.contacts),
    // The ids of the boids caught so far, or null if there are no hunters
    caught: frames.map((frame) => frame.caught ?? null),
    // The same for boids destroyed in a battle, or null if there is none
    destroyed: frames.map((frame) => frame.destroyed ?? null),
    // Fighters that are back in the hangar of their carrier
    aboard: frames.map((frame) => frame.aboard ?? []),
    // And for those that have arrived at their goal, or null if that is not the aim
    arrived: frames.map((frame) => frame.arrived ?? null),
    // Those that have got away from a battle, or null if no team can break off
    escaped: frames.map((frame) => frame.escaped ?? null),
    // The laser shots since the previous frame. `by` and `hit` are ids, and
    // `hit` is undefined for a miss. `shielded` is true if a shield stopped it.
    shots: frames.map((frame) =>
      frame.boids.filter((b) => b.shot).flatMap((b) =>
        [b.shot, ...(b.more_shots ?? [])].map((shot) => ({ by: b.id, ...shot }))),
    ),
    missiles: missiles.map((track) => ({
      ...track,
      team: missileById.get(track.id).team,
      target: missileById.get(track.id).target, // an id, or undefined in older files
      ups: findUps(track),
      thrusts: new Float32Array(frames.length).fill(20), // the engine is always on
    })),
    // Missiles that exploded, those destroyed without hurting anyone, and ECM
    blasts: frames.flatMap((frame) => frame.blasts ?? []),
    ships,
    // The parts of each kind of ship that is made from them
    designs: new Map((data.designs ?? []).map((d) => [d.ship, d.parts])),
    // What their designs say about the cockpit: what goes where, what
    // holds the windows, and the eyes of the pilot
    cockpits: new Map((data.designs ?? []).filter((d) => d.cockpit).map((d) => [d.ship, d.cockpit])),
    windows: new Map((data.designs ?? []).filter((d) => d.frame).map((d) => [d.ship, d.frame])),
    eyes: new Map((data.designs ?? []).filter((d) => d.eyes).map((d) => [d.ship, d.eyes])),
  };
  recording.teams = [...new Set(recording.boids.map((b) => b.team))].sort(
    (a, b) => a - b,
  );
  recording.bounds = findBounds(recording);
  return recording;
}

// The designs that a team flies, and those that its ships launch
export function teamDesigns({ boids, ships }, team) {
  const designs = (launched) => [...new Set(
    boids.filter((b) => b.team === team && b.launched === launched)
      .map((b) => b.ship ?? ships.get(team)),
  )];
  return { flown: designs(false), launched: designs(true) };
}

// One track per id: its state in every frame, NaN where it is absent. Boids that
// fly ships also have the directions of their nose and of their top.
function buildTracks(frames, key) {
  const tracks = new Map();
  frames.forEach((frame, index) => {
    for (const item of frame[key]) {
      let track = tracks.get(item.id);
      if (!track) {
        track = {
          id: item.id,
          first: index,
          last: index,
          states: new Float32Array(frames.length * STRIDE).fill(NaN),
        };
        if (item.forward) {
          track.forwards = new Float32Array(frames.length * 3);
          track.ups = new Float32Array(frames.length * 3);
        }
        tracks.set(item.id, track);
      }
      track.states.set(item.position, index * STRIDE);
      track.states.set(item.velocity, index * STRIDE + 3);
      if (item.alarm) {
        track.alarms ??= new Float32Array(frames.length); // calm if not in the file
        track.alarms[index] = item.alarm;
      }
      if (item.energy !== undefined) {
        track.energies ??= new Float32Array(frames.length); // from 0 to 1
        track.energies[index] = item.energy;
      }
      if (item.target !== undefined && track.forwards) {
        track.targets ??= new Int32Array(frames.length); // 0 for none
        track.targets[index] = item.target;
      }
      if (item.shields) { // how full they are at the front and the back, from 0 to 1
        track.shields ??= new Float32Array(frames.length * 2); // empty if not in the file
        track.shields.set(item.shields, index * 2);
      }
      if (item.walls) { // how full the left and right ones are, while the ship has bands
        track.walls ??= new Float32Array(frames.length * 2).fill(NaN); // without bands
        track.walls.set(item.walls, index * 2);
      }
      if (item.fuel !== undefined) {
        track.fuels ??= new Float32Array(frames.length).fill(1); // full if not in the file
        track.fuels[index] = item.fuel;
      }
      if (item.missiles) {
        track.stocks ??= new Uint16Array(frames.length); // none if not in the file
        track.stocks[index] = item.missiles;
      }
      if (item.pods) { // the numbers of the missile pods that it tows, from 1
        track.pods ??= frames.map(() => []);
        // Older files only say how many
        track.pods[index] = Array.isArray(item.pods)
          ? item.pods : Array.from({ length: item.pods }, (_, i) => i + 1);
      }
      if (item.hiding) (track.hiding ??= new Set()).add(index); // behind a band
      if (item.parts) { // the condition of each part, if any is damaged
        track.parts ??= [];
        track.parts[index] = item.parts;
      }
      if (item.computers) (track.computers ??= [])[index] = item.computers; // how each of them is
      if (item.ordered) (track.ordered ??= [])[index] = item.ordered; // the target that they chose
      // A thargon without a mothership, or a ship that has lost all its computers
      if (item.inert) track.deadFrom ??= index;
      if (item.engine !== undefined) {
        track.engines ??= new Float32Array(frames.length); // Newtonian flight
        track.engines[index] = item.engine;
        if (item.engine_limit !== undefined) { // not in older files
          track.limits ??= new Float32Array(frames.length);
          track.limits[index] = item.engine_limit;
        }
      }
      if (track.forwards) {
        track.forwards.set(item.forward, index * 3);
        track.ups.set(item.up, index * 3);
      }
      track.last = index;
    }
  });
  return [...tracks.values()].sort((a, b) => a.id - b.id);
}

// Which way is up for a boid without a ship in each frame, at right angles to its velocity.
// Up is carried along from frame to frame while leaning towards +y, so that a
// boid flying straight up or down does not suddenly roll over.
function findUps({ states, first, last }) {
  const ups = new Float32Array((states.length / STRIDE) * 3);
  const forward = [0, 0, 1];
  let up = [0, 1, 0];
  for (let frame = first; frame <= last; frame++) {
    const [x, y, z] = states.subarray(frame * STRIDE + 3, frame * STRIDE + 6);
    const speed = Math.hypot(x, y, z);
    if (speed > 0) forward.splice(0, 3, x / speed, y / speed, z / speed);
    up = perpendicular([up[0], up[1] + 0.2, up[2]], forward)
      ?? perpendicular([0, 0, 1], forward)
      ?? [0, 1, 0];
    ups.set(up, frame * 3);
  }
  return ups;
}

// How hard a boid's main engines push in each frame, in m/s^2. The file does not
// say, so this is the change in velocity that gravity does not explain. Main
// engines cannot push backwards, so braking does not count.
function findThrusts({ states, first, last }, times, bodies) {
  const thrusts = new Float32Array(times.length);
  for (let frame = first; frame < last; frame++) {
    const a = frame * STRIDE;
    const b = a + STRIDE;
    const before = gravityAt(states, frame, bodies);
    const after = gravityAt(states, frame + 1, bodies);
    const velocity = states.subarray(a + 3, a + 6);
    const speed = Math.hypot(...velocity);
    let total = 0;
    let along = 0;
    for (let i = 0; i < 3; i++) {
      const thrust =
        (states[b + 3 + i] - states[a + 3 + i]) / (times[frame + 1] - times[frame]) -
        (before[i] + after[i]) / 2;
      total += thrust * thrust;
      if (speed > 0) along += (thrust * velocity[i]) / speed;
    }
    const backwards = Math.min(along, 0);
    thrusts[frame] = Math.sqrt(Math.max(total - backwards * backwards, 0));
  }
  if (last > first) thrusts[last] = thrusts[last - 1];
  return thrusts;
}

// The same for a ship with classic flight. It turns without using its engines, and gravity does not
// affect it, so only gaining speed counts.
function findEngineThrusts({ states, first, last }, times) {
  const thrusts = new Float32Array(times.length);
  const speedAt = (frame) =>
    Math.hypot(...states.subarray(frame * STRIDE + 3, frame * STRIDE + 6));
  for (let frame = first; frame < last; frame++) {
    const gain = speedAt(frame + 1) - speedAt(frame);
    thrusts[frame] = Math.max(gain / (times[frame + 1] - times[frame]), 0);
  }
  if (last > first) thrusts[last] = thrusts[last - 1];
  return thrusts;
}

// The same rule as Flock.Gravity.Point_Mass_Gravity in the simulator.
function gravityAt(states, frame, bodies) {
  const total = [0, 0, 0];
  const a = frame * STRIDE;
  for (const body of bodies) {
    if (!body.mu) continue;
    const offset = [0, 1, 2].map((i) => body.states[a + i] - states[a + i]);
    const distance = Math.max(Math.hypot(...offset), body.radius);
    for (let i = 0; i < 3; i++) total[i] += (body.mu * offset[i]) / distance ** 3;
  }
  return total;
}

// The unit vector nearest to v at right angles to the unit vector `axis`, or
// null if they are parallel.
function perpendicular(v, axis) {
  const along = v[0] * axis[0] + v[1] * axis[1] + v[2] * axis[2];
  const across = v.map((value, i) => value - along * axis[i]);
  const length = Math.hypot(...across);
  return length > 1e-3 ? across.map((value) => value / length) : null;
}

// The box around every boid, whole obstacle and goal, over all frames. Ships
// that nobody flies do not count, since they can drift very far.
function findBounds({ boids, obstacles, goals }) {
  const min = [Infinity, Infinity, Infinity];
  const max = [-Infinity, -Infinity, -Infinity];
  for (const track of [...boids, ...obstacles]) {
    const radius = track.radius ?? 0;
    const last = track.deadFrom ?? track.last;
    for (let frame = track.first; frame <= last; frame++) {
      for (let axis = 0; axis < 3; axis++) {
        const value = track.states[frame * STRIDE + axis];
        if (value - radius < min[axis]) min[axis] = value - radius;
        if (value + radius > max[axis]) max[axis] = value + radius;
      }
    }
  }
  for (const goal of goals.flat()) {
    for (let axis = 0; axis < 3; axis++) {
      min[axis] = Math.min(min[axis], goal.position[axis] - goal.radius);
      max[axis] = Math.max(max[axis], goal.position[axis] + goal.radius);
    }
  }
  if (min[0] > max[0]) throw new Error('This file has no boids or obstacles.');
  return { min, max };
}

// What the energy of a boid in the file stands for. Ships made from parts have a hull,
// which does not recover. The others have energy, which does.
export function strengthName({ designs, ships }, boid) {
  return designs.has(boid.ship ?? ships.get(boid.team)) ? 'Hull' : 'Energy';
}

// What kinds of parts a boid's ship has lost, such as ['fuel tank'].
export function brokenParts({ designs, ships }, boid, frame) {
  const design = designs.get(boid.ship ?? ships.get(boid.team));
  const conditions = boid.parts?.[frame];
  if (!design || !conditions) return [];
  return design.filter((_, i) => conditions[i] === 0)
    .map(({ kind }) => kind.replaceAll('_', ' '));
}

// The boids that were destroyed, where, and when: at the first frame without them.
// Fighters in a hangar go down with their carrier, and do not explode themselves.
// Ships made from parts break up instead: see breakup.js.
export function findExplosions({ boids, times, destroyed, aboard, designs, ships }) {
  const ids = new Set(destroyed.at(-1) ?? []);
  return boids
    .filter((boid) => ids.has(boid.id) && !aboard[boid.last + 1]?.includes(boid.id)
      && !designs.has(boid.ship ?? ships.get(boid.team)))
    .map((boid) => {
      const time = times[Math.min(boid.last + 1, times.length - 1)];
      const elapsed = time - times[boid.last];
      const at = boid.last * STRIDE;
      return {
        time,
        size: boid.radius ?? 1,
        position: [0, 1, 2].map(
          (i) => boid.states[at + i] + boid.states[at + 3 + i] * elapsed,
        ),
      };
    });
}

const BOLT_SPEED = 600; // m/s
const GOLDEN = 0.618034;

// The laser shots as bolts that fly from the weapon to where they hit, in order of
// arrival. The file only says between which frames a ship fired. A bolt arrives between
// those frames, so before the explosion that it causes. When exactly differs from weapon
// to weapon, but stays the same for each, so that a weapon fires at a steady rhythm.
export function findBolts({ boids, times, shots }) {
  const byId = new Map(boids.map((boid) => [boid.id, boid]));
  const bolts = shots.flatMap((list, frame) => {
    const weapons = new Map(); // how many shots of each ship came before in the list
    return list.map((shot) => {
      const weapon = weapons.get(shot.by) ?? 0;
      weapons.set(shot.by, weapon + 1);
      const { states } = byId.get(shot.by);
      const length = Math.hypot(...shot.end.map((x, i) => x - states[frame * STRIDE + i]));
      const share = (shot.by * GOLDEN + weapon / 2) % 1;
      const before = times[Math.max(frame - 1, 0)];
      const arrives = times[frame] - share * (times[frame] - before);
      return { ...shot, fired: arrives - length / BOLT_SPEED, arrives };
    });
  });
  return bolts.sort((a, b) => a.arrives - b.arrives);
}

// The simulator's step at this time. There can be several between two frames.
export function stepAt({ times, steps }, time) {
  const frame = frameAt(times, time);
  if (frame + 1 === times.length || time <= times[frame]) return steps[frame];
  const share = (time - times[frame]) / (times[frame + 1] - times[frame]);
  return Math.floor(steps[frame] + share * (steps[frame + 1] - steps[frame]) + 1e-6);
}

// The last frame at or before the time.
export function frameAt(times, time) {
  let low = 0;
  let high = times.length - 1;
  while (low < high) {
    const middle = Math.ceil((low + high) / 2);
    if (times[middle] <= time) low = middle;
    else high = middle - 1;
  }
  return low;
}

// Writes the position and velocity at the given time to `out`, and returns
// whether the item exists then. A lost item keeps its last known state.
// For boids, also writes how alarmed they are, the thrust, and the forward and up directions, which
// are only roughly unit vectors at right angles.
// Between frames, a cubic curve matches position and velocity at both ends.
export function sampleTrack(track, times, time, out) {
  const { states } = track;
  const now = frameAt(times, time);
  let frame = Math.min(Math.max(now, track.first), track.last);
  while (Number.isNaN(states[frame * STRIDE])) frame--; // a fighter that is in its hangar
  const a = frame * STRIDE;
  const present = now === frame;

  if (!present || frame === track.last || Number.isNaN(states[a + STRIDE]) || time <= times[frame]) {
    // Lost at some point before the next frame: carry on in a straight line
    const elapsed =
      present && frame + 1 < times.length ? Math.max(time - times[frame], 0) : 0;
    for (let i = 0; i < 3; i++) {
      out.position[i] = states[a + i] + states[a + 3 + i] * elapsed;
      out.velocity[i] = states[a + 3 + i];
      if (track.ups) {
        out.up[i] = track.ups[frame * 3 + i];
        out.forward[i] = track.forwards?.[frame * 3 + i] ?? out.velocity[i];
      }
    }
    if (track.thrusts) out.thrust = track.thrusts[frame];
    out.alarm = track.alarms?.[frame] ?? 0;
    return present;
  }

  const b = a + STRIDE;
  const h = times[frame + 1] - times[frame];
  const s = (time - times[frame]) / h;
  const s2 = s * s;
  const s3 = s2 * s;
  for (let i = 0; i < 3; i++) {
    const p0 = states[a + i];
    const p1 = states[b + i];
    const v0 = states[a + 3 + i];
    const v1 = states[b + 3 + i];
    out.position[i] =
      (2 * s3 - 3 * s2 + 1) * p0 +
      (s3 - 2 * s2 + s) * h * v0 +
      (3 * s2 - 2 * s3) * p1 +
      (s3 - s2) * h * v1;
    out.velocity[i] = v0 + (v1 - v0) * s;
    if (track.ups) {
      const u0 = track.ups[frame * 3 + i];
      out.up[i] = u0 + (track.ups[frame * 3 + 3 + i] - u0) * s;
      out.forward[i] = out.velocity[i];
      if (track.forwards) {
        const f0 = track.forwards[frame * 3 + i];
        out.forward[i] = f0 + (track.forwards[frame * 3 + 3 + i] - f0) * s;
      }
    }
  }
  const alarm = track.alarms?.[frame] ?? 0;
  out.alarm = alarm + ((track.alarms?.[frame + 1] ?? 0) - alarm) * s;
  if (track.thrusts) {
    out.thrust =
      track.thrusts[frame] + (track.thrusts[frame + 1] - track.thrusts[frame]) * s;
  }
  return true;
}
