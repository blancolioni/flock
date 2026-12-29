import { test } from 'node:test';
import assert from 'node:assert/strict';
import { teamColours } from '../src/colours.js';

const usual = teamColours([1, 2, 3, 4], new Map());

test('gives each team its own colour', () => {
  assert.equal(new Set(Object.values(usual)).size, 4);
});

test('a ship keeps its colour, whatever team flies it', () => {
  const colours = teamColours([1, 2], new Map([[1, 'viper'], [2, 'thargoid']]));
  assert.deepEqual(colours, { 1: usual[3], 2: usual[4] });
});

test('teams with the same ship have different colours', () => {
  const teams = [1, 2, 3, 4, 5, 6, 7, 8];
  const colours = teamColours(teams, new Map(teams.map((t) => [t, 'viper'])));
  assert.equal(colours[1], usual[3]);
  assert.equal(new Set(Object.values(colours)).size, 8);
});

test('starts again when there are more teams than colours', () => {
  const colours = teamColours([1, 2, 3, 4, 5, 6, 7, 8, 9], new Map());
  assert.equal(colours[9], usual[1]);
});
