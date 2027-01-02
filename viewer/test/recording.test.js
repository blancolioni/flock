import { test } from 'node:test';
import assert from 'node:assert/strict';
import {
  brokenParts, findBolts, findExplosions, frameAt, parseRecording, sampleTrack, stepAt, strengthName,
  teamDesigns,
} from '../src/recording.js';

const boid = (id, position, velocity, team = 1) => ({ id, team, position, velocity });
const file = (frames, obstacles = []) =>
  JSON.stringify({
    format: 'flock-2',
    obstacles,
    frames: frames.map((frame, i) => ({
      step: i, time: i * 2, lost: 0, contacts: 0, obstacles: [], ...frame,
    })),
  });
const sample = (recording, index, time) => {
  const out = { position: [], velocity: [], forward: [], up: [] };
  const present = sampleTrack(recording.boids[index], recording.times, time, out);
  return { present, position: out.position, velocity: out.velocity };
};

test('names boids and collects teams', () => {
  const r = parseRecording(file([
    { boids: [boid(2, [0, 0, 0], [0, 0, 0], 2), boid(1, [0, 0, 0], [0, 0, 0], 1)] },
  ]));
  assert.deepEqual(r.boids.map((b) => b.name), ['Boid 1', 'Boid 2']);
  assert.deepEqual(r.teams, [1, 2]);
});

test('names ships after what their team flies', () => {
  const still = (id, team) => boid(id, [0, 0, 0], [0, 0, 0], team);
  const r = parseRecording(JSON.stringify({
    ...JSON.parse(file([
      { boids: [still(1, 1), still(2, 1), still(3, 2)] },
      { boids: [still(1, 1), still(3, 2), { ...still(4, 2), ship: 'thargon' }] },
    ])),
    teams: [{ team: 1, ship: 'light_fighter' }, { team: 2, ship: 'thargoid' }],
  }));
  assert.deepEqual(
    r.boids.map((b) => b.name),
    ['Light fighter 1', 'Light fighter 2', 'Thargoid 1', 'Thargon 1'],
  );
});

test('reads a team with ships of several designs', () => {
  const still = (id, team) => boid(id, [0, 0, 0], [0, 0, 0], team);
  const r = parseRecording(JSON.stringify({
    ...JSON.parse(file([
      { boids: [still(1, 1), still(2, 1), still(3, 1), still(4, 2)] },
      { boids: [still(1, 1), still(2, 1), still(4, 2), { ...still(5, 1), ship: 'scout' }] },
    ])),
    teams: [
      { team: 1, ship: 'carrier', others: [{ id: 2, ship: 'scout' }, { id: 3, ship: 'trader' }] },
      { team: 2, ship: 'viper' },
    ],
  }));
  assert.deepEqual(
    r.boids.map((b) => b.name), ['Carrier 1', 'Scout 1', 'Trader 1', 'Viper 1', 'Scout 2'],
  );
  assert.deepEqual(r.boids.map((b) => b.launched), [false, false, false, false, true]);
  assert.deepEqual(
    teamDesigns(r, 1), { flown: ['carrier', 'scout', 'trader'], launched: ['scout'] },
  );
  assert.deepEqual(teamDesigns(r, 2), { flown: ['viper'], launched: [] });
});

test('bounds cover all frames and whole obstacles', () => {
  const r = parseRecording(file(
    [
      { boids: [boid(1, [-5, 0, 1], [0, 0, 0])] },
      {
        boids: [boid(1, [3, 40, 2], [0, 0, 0])],
        obstacles: [{ id: 1, position: [0, 0, 0], velocity: [0, 0, 0] }],
      },
    ],
    [{ id: 1, radius: 10, mu: 0, atmosphere: null }],
  ));
  assert.deepEqual(r.bounds, { min: [-10, -10, -10], max: [10, 40, 10] });
});

test('goals are read, included in the bounds, and optional', () => {
  const boids = [boid(1, [0, 0, 0], [0, 0, 0])];
  const goal = { team: 1, position: [50, 0, 0], radius: 5, reached: 2 };
  const r = parseRecording(file([{ boids }, { boids, goals: [goal] }]));
  assert.deepEqual(r.goals, [[], [goal]]);
  assert.deepEqual(r.bounds, { min: [0, -5, -5], max: [55, 5, 5] });
});

test('hides waypoints from battles, but not a haven', () => {
  const at = (team, x, extra) => ({ team, position: [x, 0, 0], radius: 5, reached: 0, ...extra });
  const r = parseRecording(file([
    { destroyed: [], boids: [boid(1, [0, 0, 0], [0, 0, 0])],
      goals: [at(1, 50, { haven: true }), at(2, 900)] },
  ]));
  assert.deepEqual(r.goals[0].map((g) => g.team), [1]);
  assert.equal(r.bounds.max[0], 55);
});

test('finds the frame for a time', () => {
  const times = [0, 2, 4];
  assert.deepEqual([-1, 0, 1.9, 2, 4, 9].map((t) => frameAt(times, t)), [0, 0, 0, 1, 2, 2]);
});

test('interpolates along a curve through both frames', () => {
  // x = t^2, which a cubic reproduces exactly
  const r = parseRecording(file([
    { boids: [boid(1, [0, 0, 0], [0, 0, 0])] },
    { boids: [boid(1, [4, 0, 0], [4, 0, 0])] },
  ]));
  assert.equal(sample(r, 0, 0).position[0], 0);
  assert.equal(sample(r, 0, 1).position[0], 1);
  assert.equal(sample(r, 0, 1).velocity[0], 2);
  assert.equal(sample(r, 0, 2).position[0], 4);
});

test('up stays at right angles to the velocity and never jumps', () => {
  // A loop in the x-y plane, passing through straight up and straight down
  const count = 60;
  const r = parseRecording(file(Array.from({ length: count }, (_, i) => {
    const angle = (i / count) * 4 * Math.PI;
    return { boids: [boid(1, [0, 0, 0], [Math.cos(angle), Math.sin(angle), 0.1])] };
  })));
  const { ups, states } = r.boids[0];
  const dot = (a, b) => a[0] * b[0] + a[1] * b[1] + a[2] * b[2];
  for (let i = 0; i < count; i++) {
    const up = ups.slice(3 * i, 3 * i + 3);
    assert.ok(Math.abs(dot(up, up) - 1) < 1e-5);
    assert.ok(Math.abs(dot(up, states.slice(6 * i + 3, 6 * i + 6))) < 1e-5);
    if (i > 0) assert.ok(dot(up, ups.slice(3 * i - 3, 3 * i)) > 0.8, `frame ${i}`);
  }
});

test('thrust is what gravity does not explain, except braking', () => {
  // Frames are 2 s apart
  const thrust = (from, to, obstacles = [], items = []) =>
    parseRecording(file([
      { boids: [boid(1, [10, 0, 0], from)], obstacles: items },
      { boids: [boid(1, [10, 0, 0], to)], obstacles: items },
    ], obstacles)).boids[0].thrusts[0];
  assert.equal(thrust([0, 5, 0], [0, 5, 0]), 0);
  assert.equal(thrust([0, 5, 0], [0, 9, 0]), 2);
  assert.equal(thrust([0, 5, 0], [6, 5, 0]), 3);
  assert.equal(thrust([0, 5, 0], [0, 1, 0]), 0);

  const planet = [{ id: 1, radius: 1, mu: 100, atmosphere: null }];
  const at = [{ id: 1, position: [0, 0, 0], velocity: [0, 0, 0] }];
  assert.ok(thrust([0, 5, 0], [-2, 5, 0], planet, at) < 1e-6); // falling
  assert.ok(Math.abs(thrust([0, 5, 0], [0, 5, 0], planet, at) - 1) < 1e-6); // hovering
});

test('ships use the attitude in the file, and only glow when gaining speed', () => {
  const ship = (velocity, forward, up) =>
    ({ ...boid(1, [0, 0, 0], velocity), radius: 2.9, forward, up });
  const r = parseRecording(file([
    { boids: [ship([0, 0, 0], [1, 0, 0], [0, 0, 1])] },
    { boids: [ship([0, 6, 0], [0, 1, 0], [0, 0, 1])] },
    { boids: [ship([6, 0, 0], [1, 0, 0], [0, 1, 0])] },
  ]));
  assert.equal(r.boids[0].radius, 2.9);
  const at = (time) => {
    const out = { position: [], velocity: [], forward: [], up: [] };
    sampleTrack(r.boids[0], r.times, time, out);
    return [out.forward, out.up, out.thrust];
  };
  assert.deepEqual(at(0), [[1, 0, 0], [0, 0, 1], 3]);
  assert.deepEqual(at(1).slice(0, 2), [[0.5, 0.5, 0], [0, 0, 1]]);
  assert.deepEqual(at(4), [[1, 0, 0], [0, 1, 0], 0]);
});

test('a ship with Newtonian flight glows as its engine says', () => {
  // Drifting along x while pointing along y
  const ship = (engine) => ({
    ...boid(1, [0, 0, 0], [5, 0, 0]), radius: 2.9, engine, forward: [0, 1, 0], up: [0, 0, 1],
  });
  const r = parseRecording(file([{ boids: [ship(0)] }, { boids: [ship(4)] }]));
  const out = { position: [], velocity: [], forward: [], up: [] };
  sampleTrack(r.boids[0], r.times, 1, out);
  assert.equal(out.thrust, 2);
  assert.deepEqual(out.forward, [0, 1, 0]);
});

test('reads catches and alarm, which are both optional', () => {
  const calm = boid(1, [0, 0, 0], [0, 0, 0]);
  const prey = boid(2, [0, 0, 0], [0, 0, 0]);
  const r = parseRecording(file([
    { boids: [calm, prey], caught: [] },
    { boids: [calm, { ...prey, alarm: 0.5 }], caught: [] },
    { boids: [calm], caught: [2] },
  ]));
  assert.deepEqual(r.caught, [[], [], [2]]);
  const alarm = (index, time) => {
    const out = { position: [], velocity: [], forward: [], up: [] };
    sampleTrack(r.boids[index], r.times, time, out);
    return out.alarm;
  };
  assert.deepEqual([0, 1, 2, 4].map((t) => alarm(1, t)), [0, 0.25, 0.5, 0.5]);
  assert.deepEqual([0, 1].map((t) => alarm(0, t)), [0, 0]);
  assert.deepEqual(parseRecording(file([{ boids: [calm] }])).caught, [null]);
});

test('a boid without a ship faces the way it moves', () => {
  const r = parseRecording(file([{ boids: [boid(1, [0, 0, 0], [0, 5, 0])] }]));
  const out = { position: [], velocity: [], forward: [], up: [] };
  sampleTrack(r.boids[0], r.times, 0, out);
  assert.deepEqual(out.forward, [0, 5, 0]);
});

test('a lost boid disappears and keeps its last state', () => {
  const r = parseRecording(file([
    { boids: [boid(1, [1, 0, 0], [3, 0, 0])] },
    { boids: [] },
    { boids: [] },
  ]));
  assert.deepEqual(sample(r, 0, 1), { present: true, position: [4, 0, 0], velocity: [3, 0, 0] });
  assert.deepEqual(sample(r, 0, 3), { present: false, position: [1, 0, 0], velocity: [3, 0, 0] });
});

test('rejects files it cannot show', () => {
  assert.throws(() => parseRecording('nope'), /valid JSON/);
  assert.throws(() => parseRecording('{"format": "flock-1"}'), /flock-1/);
  assert.throws(() => parseRecording('null'), /no format/);
  assert.throws(() => parseRecording(file([])), /no frames/);
});

test('reads the shots, energy and ships of a battle', () => {
  const r = parseRecording(JSON.stringify({
    ...JSON.parse(file([
      { destroyed: [], boids: [
        { ...boid(1, [0, 0, 0], [0, 0, 0]), energy: 1 },
        { ...boid(2, [9, 0, 0], [0, 0, 0], 2), energy: 1 },
      ] },
      { destroyed: [], boids: [
        { ...boid(1, [0, 0, 0], [0, 0, 0]), energy: 1, shot: { end: [8, 0, 0], hit: 2 } },
        { ...boid(2, [9, 0, 0], [0, 0, 0], 2), energy: 0.5, shot: { end: [0, 5, 0] } },
      ] },
    ])),
    teams: [{ team: 1, ship: 'viper' }, { team: 2, ship: 'viper' }],
  }));
  assert.deepEqual(r.shots, [[], [
    { by: 1, end: [8, 0, 0], hit: 2 }, { by: 2, end: [0, 5, 0] },
  ]]);
  assert.deepEqual([...r.boids[1].energies], [1, 0.5]);
  assert.equal(r.ships.get(2), 'viper');
  assert.deepEqual(r.destroyed, [[], []]);
});

test('reads several shots of one ship, and what ships are made of', () => {
  const parts = [{ kind: 'hull', position: [0, 0, 0], extent: [1, 1, 1] }];
  const r = parseRecording(JSON.stringify({
    ...JSON.parse(file([{ boids: [
      { ...boid(1, [0, 0, 0], [0, 0, 0]), shot: { end: [8, 0, 0] },
        more_shots: [{ end: [0, 8, 0], hit: 2 }] },
    ] }])),
    designs: [{ ship: 'scout', parts }],
  }));
  assert.deepEqual(r.shots, [[{ by: 1, end: [8, 0, 0] }, { by: 1, end: [0, 8, 0], hit: 2 }]]);
  assert.deepEqual(r.designs.get('scout'), parts);
});

test('knows which boids have arrived, if that is the aim', () => {
  const start = [boid(1, [0, 0, 0], [0, 0, 0])];
  const r = parseRecording(file([{ arrived: [], boids: start }, { arrived: [1], boids: [] }]));
  assert.deepEqual(r.arrived, [[], [1]]);
  assert.deepEqual(findExplosions(r), []);
  assert.deepEqual(parseRecording(file([{ boids: start }])).arrived, [null]);
});

test('knows which ships have escaped, if any team can break off', () => {
  const start = [boid(1, [0, 0, 0], [0, 0, 0])];
  const r = parseRecording(file([{ escaped: [], destroyed: [], boids: start }, { escaped: [1], destroyed: [], boids: [] }]));
  assert.deepEqual(r.escaped, [[], [1]]);
  assert.deepEqual(findExplosions(r), []);
  assert.deepEqual(parseRecording(file([{ boids: start }])).escaped, [null]);
});

test('counts the steps of the simulator, also between frames', () => {
  const r = { times: [0, 0.5, 1], steps: [0, 5, 10] };
  assert.deepEqual([0, 0.1, 0.49, 0.5, 0.75, 1].map((t) => stepAt(r, t)), [0, 1, 4, 5, 7, 10]);
});

test('says which parts a ship has lost, and when', () => {
  const part = (kind) => ({ kind, position: [0, 0, 0], extent: [1, 1, 1] });
  const ship = { ...boid(1, [0, 0, 0], [0, 0, 0]), energy: 1 };
  const r = parseRecording(JSON.stringify({
    ...JSON.parse(file([{ boids: [ship] }, { boids: [{ ...ship, parts: [0.5, 0, 0.01] }] }])),
    teams: [{ team: 1, ship: 'scout' }],
    designs: [{ ship: 'scout', parts: [part('hull'), part('fuel_tank'), part('drive')] }],
  }));
  assert.equal(strengthName(r, r.boids[0]), 'Hull');
  assert.equal(strengthName(r, { ...r.boids[0], ship: 'thargon' }), 'Energy');
  assert.deepEqual(brokenParts(r, r.boids[0], 0), []);
  assert.deepEqual(brokenParts(r, r.boids[0], 1), ['fuel tank']);
});

test('finds where and when ships explode, but not those lost otherwise', () => {
  const r = parseRecording(file([
    { destroyed: [], boids: [boid(1, [0, 0, 0], [1, 0, 0]), boid(2, [0, 0, 0], [0, 0, 0])] },
    { destroyed: [1], lost: 1, boids: [] },
  ]));
  assert.deepEqual(findExplosions(r), [{ time: 2, size: 1, position: [2, 0, 0] }]);
});

test('reads thargons that are launched and go dead', () => {
  const thargon = (x, extra) => ({ ...boid(9, [x, 0, 0], [0, 0, 0]), ship: 'thargon', energy: 1, ...extra });
  const mother = { ...boid(1, [0, 0, 0], [0, 0, 0]), energy: 1 };
  const r = parseRecording(file([
    { destroyed: [], boids: [mother] },
    { destroyed: [], boids: [mother, thargon(5)] },
    { destroyed: [1], boids: [thargon(6, { inert: true })] },
    { destroyed: [1], boids: [thargon(900, { inert: true })] },
  ]));
  assert.deepEqual(
    r.boids.map(({ name, ship, first, deadFrom }) => ({ name, ship, first, deadFrom })),
    [
      { name: 'Boid 1', ship: undefined, first: 0, deadFrom: undefined },
      { name: 'Thargon 1', ship: 'thargon', first: 1, deadFrom: 2 },
    ],
  );
  assert.equal(sample(r, 1, 0).present, false);
  assert.equal(r.bounds.max[0], 6); // does not follow the one that drifts away
});

test('reads fighters that land and are launched again', () => {
  const carrier = { ...boid(1, [0, 0, 0], [0, 0, 0]), energy: 1 };
  const fighter = (x) => ({ ...boid(2, [x, 0, 0], [1, 0, 0]), ship: 'light_fighter', energy: 1 });
  const r = parseRecording(file([
    { destroyed: [], aboard: [], boids: [carrier, fighter(5)] },
    { destroyed: [], aboard: [2], boids: [carrier] },
    { destroyed: [], aboard: [], boids: [carrier, fighter(7)] },
    { destroyed: [], aboard: [2], boids: [carrier] },
    { destroyed: [1, 2], aboard: [], boids: [] },
  ]));
  assert.deepEqual([0, 2, 4, 6].map((t) => sample(r, 1, t).present), [true, false, true, false]);
  assert.deepEqual(sample(r, 1, 1).position, [6, 0, 0]); // not halfway to nowhere
  assert.deepEqual(sample(r, 1, 3).position, [5, 0, 0]); // where it was last seen
  assert.equal(r.boids[1].name, 'Light fighter 1');
  assert.deepEqual(findExplosions(r).map((e) => e.position[0]), [0]); // only the carrier
  assert.equal(r.bounds.max[0], 7);
});

test('reads missiles and blasts', () => {
  const boids = [boid(1, [0, 0, 0], [0, 0, 0])];
  const missile = { id: 1, team: 2, position: [30, 0, 0], velocity: [-30, 0, 0] };
  const blast = { kind: 'explosion', time: 2.5, position: [1, 0, 0], radius: 1.3 };
  const r = parseRecording(file([{ boids }, { boids, missiles: [missile] }, { boids, blasts: [blast] }]));
  assert.equal(r.missiles.length, 1);
  assert.equal(r.missiles[0].team, 2);
  assert.equal(r.missiles[0].first, 1);
  assert.deepEqual(r.blasts, [blast]);
  const quiet = parseRecording(file([{ boids }]));
  assert.deepEqual([quiet.missiles, quiet.blasts], [[], []]);
});

test('has no battle in other files', () => {
  const r = parseRecording(file([{ boids: [boid(1, [0, 0, 0], [0, 0, 0])] }]));
  assert.deepEqual([r.destroyed, r.shots, r.ships.size], [[null], [[]], 0]);
  assert.deepEqual(findExplosions(r), []);
});

test('reads shields, and which shots they stop', () => {
  const target = (shields) => ({ ...boid(2, [0, 0, 0], [0, 0, 0], 2), shields });
  const shooter = boid(1, [60, 0, 0], [0, 0, 0]);
  const shot = { end: [0, 0, 0], hit: 2 };
  const r = parseRecording(file([
    { boids: [shooter, target([0.5, 1])] },
    { boids: [{ ...shooter, shot: { ...shot, shielded: true } }, target([0.25, 1])] },
    { boids: [{ ...shooter, shot }, target([0, 1])] },
  ]));
  assert.deepEqual(findBolts(r).map((b) => b.shielded), [true, undefined]);
  assert.deepEqual([...r.boids[1].shields], [0.5, 1, 0.25, 1, 0, 1]);
});

test('reads the walls of ships with bands, and when they hide', () => {
  const ship = (more) => ({ ...boid(1, [0, 0, 0], [0, 0, 0]), ...more });
  const r = parseRecording(file([
    { boids: [ship({ walls: [1, 0.5] }), boid(2, [9, 0, 0], [0, 0, 0])] },
    { boids: [ship({ walls: [0, 0.02], hiding: true }), boid(2, [9, 0, 0], [0, 0, 0])] },
    { boids: [ship({}), boid(2, [9, 0, 0], [0, 0, 0])] },
  ]));
  assert.deepEqual([...r.boids[0].walls], [1, 0.5, 0, Math.fround(0.02), NaN, NaN]);
  assert.deepEqual([...r.boids[0].hiding], [1]);
  assert.equal(r.boids[1].walls, undefined);
});

test('keeps which shots are those of a lance', () => {
  const ships = [boid(1, [0, 0, 0], [0, 0, 0]), boid(2, [40, 0, 0], [0, 0, 0], 2)];
  const lance = { end: [40, 0, 0], hit: 2, shielded: true, lance: true };
  const r = parseRecording(file([
    { boids: ships },
    { boids: [{ ...ships[0], shot: lance, more_shots: [{ end: [40, 0, 0], hit: 2 }] }, ships[1]] },
  ]));
  assert.deepEqual(findBolts(r).map((b) => b.lance).sort(), [true, undefined]);
});

test('turns shots into bolts that arrive before the frame that has them', () => {
  const ships = [boid(1, [0, 0, 0], [0, 0, 0]), boid(2, [60, 0, 0], [0, 0, 0], 2)];
  const firing = [
    { ...ships[0], shot: { end: [60, 0, 0], hit: 2 }, more_shots: [{ end: [0, 120, 0] }] },
    { ...ships[1], shot: { end: [0, 0, 0], hit: 1 } },
  ];
  const bolts = findBolts(parseRecording(file([{ boids: ships }, { boids: firing }, { boids: firing }])));
  assert.equal(bolts.length, 6);
  for (const [i, bolt] of bolts.entries()) {
    const frame = i < 3 ? 1 : 2;
    assert.ok(bolt.arrives > 2 * (frame - 1) && bolt.arrives <= 2 * frame);
    assert.ok(Math.abs(bolt.arrives - bolt.fired - (bolt.end[1] ? 0.2 : 0.1)) < 1e-6);
    if (i) assert.ok(bolt.arrives > bolts[i - 1].arrives);
    if (i > 2) assert.ok(Math.abs(bolt.arrives - bolts[i - 3].arrives - 2) < 1e-6);
  }
  assert.deepEqual(findBolts(parseRecording(file([{ boids: ships }]))), []);
});
