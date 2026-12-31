import { test } from 'node:test';
import assert from 'node:assert/strict';
import { parseRecording } from '../src/recording.js';
import { damageReport, latestMessages } from '../src/report.js';

const KINDS = ['hull', 'fuel_tank', 'fuel_tank', 'weapon', 'thrusters', 'power_plant'];

// A ship with these parts, and what it is like in each frame
const report = (states, { blasts = [], destroyed = [], design = KINDS } = {}) => {
  const recording = parseRecording(JSON.stringify({
    format: 'flock-2', obstacles: [], teams: [{ team: 1, ship: 'gunboat' }],
    designs: design ? [{
      ship: 'gunboat', parts: design.map((kind) => ({ kind, position: [0, 0, 0], extent: [1, 1, 1] })),
    }] : [],
    frames: states.map((state, time) => ({
      step: time, time, lost: 0, contacts: 0, obstacles: [], destroyed: time === states.length - 1 ? destroyed : [],
      blasts: blasts.filter((blast) => Math.ceil(blast.time) === time),
      boids: state ? [{
        id: 1, team: 1, position: [0, 0, 0], velocity: [0, 0, 0], forward: [0, 0, 1], up: [0, 1, 0],
        radius: 2, energy: 1, ...state,
      }] : [],
    })),
  }));
  return { recording, boid: recording.boids[0], messages: damageReport(recording, recording.boids[0]) };
};
const levels = (messages) => messages.map(({ time, level }) => [time, level]);

test('says nothing about a ship that is as good as new', () => {
  assert.deepEqual(report([{}, {}]).messages, []);
});

test('reports each part when it is damaged, about to fail and broken', () => {
  const { messages } = report([{}, 0.9, 0.8, 0.2, 0].map((c) => (
    typeof c === 'number' ? { parts: [1, 1, 1, c, 1, 1] } : c)));
  assert.deepEqual(levels(messages), [[1, 'damaged'], [3, 'failing'], [4, 'broken']]);
  assert.deepEqual(messages.map(({ text }) => text), [
    'Damage to the weapon', 'The weapon is close to failure', 'The weapon is out of action',
  ]);
});

test('has one line for all parts of a kind', () => {
  const one = report([{}, { parts: [1, 0.5, 1, 1, 1, 1] }]).messages;
  const both = report([{}, { parts: [1, 0.5, 0.6, 1, 1, 1] }]).messages;
  assert.deepEqual(one.map(({ text }) => text), ['Damage to one of the fuel tanks']);
  assert.deepEqual(both.map(({ text }) => text), ['Damage to the fuel tanks']);
});

test('reports explosions when they happen, and not again as broken parts', () => {
  const blasts = [2, 6].map((part) => ({ kind: 'explodium', time: 0.4, position: [0, 0, 0], radius: 0.1, ship: 1, part }));
  const others = [{ ...blasts[0], ship: 2 }, { kind: 'pod', time: 0.4, position: [0, 0, 0], ship: 1, pod: 1 }];
  const { messages } = report([{}, { parts: [1, 0, 1, 1, 0, 0] }], { blasts: [...blasts, ...others] });
  assert.deepEqual(levels(messages), [[0.4, 'exploded'], [0.4, 'exploded'], [1, 'broken']]);
  assert.deepEqual(messages.map(({ text }) => text), [
    'Explosion in one of the fuel tanks!', 'Explosion in the power plant!', 'The thrusters are out of action',
  ]);
});

test('notices a chain reaction', () => {
  const blasts = [2, 3, 4, 6].map((part) => ({ kind: 'explodium', time: 0.4, position: [0, 0, 0], radius: 0.1, ship: 1, part }));
  const { messages } = report([{}, null], { blasts, destroyed: [1] });
  // Both tanks have one line
  assert.deepEqual(levels(messages), [...Array(4).fill([0.4, 'exploded']), [1, 'exploded']]);
  assert.match(messages[3].text, /Chain reaction/);
  assert.match(messages[4].text, /Structural failure/);
});

test('reports how much of the hull is left, once', () => {
  const { messages } = report([1, 0.7, 0.65, 0.2].map((energy) => ({ energy })));
  assert.deepEqual(messages.map(({ time }) => time), [1, 3]);
  assert.match(messages[0].text, /below 75%/);
  assert.match(messages[1].text, /below 25%/);
});

test('reports energy again when it has come back', () => {
  const { messages } = report([1, 0.4, 0.55, 0.45, 0.9, 0.4].map((energy) => ({ energy })), { design: null });
  assert.deepEqual(messages.map(({ time }) => time), [1, 5]);
});

test('has the last messages at any time', () => {
  const { recording, boid, messages } = report([{}, ...[0.9, 0.2, 0].map((c) => ({ parts: [1, 1, 1, c, 1, 1] }))]);
  assert.equal(messages.length, 3);
  assert.deepEqual(latestMessages(recording, boid, 0.5, 5), []);
  assert.deepEqual(latestMessages(recording, boid, 2.5, 5).map(({ index }) => index), [0, 1]);
  assert.deepEqual(latestMessages(recording, boid, 9, 2).map(({ index }) => index), [1, 2]);
});
