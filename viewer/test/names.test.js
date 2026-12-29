import { test } from 'node:test';
import assert from 'node:assert/strict';
import { designName, nameShips } from '../src/names.js';

test('makes a readable name of any design', () => {
  assert.equal(designName('gunboat'), 'Gunboat');
  assert.equal(designName('type_7_patrol_boat'), 'Type 7 patrol boat');
});

test('numbers each class on its own', () => {
  assert.deepEqual(
    nameShips(['trader', 'trader', 'light_fighter', 'fer_de_lance', 'trader']),
    ['Trader 1', 'Trader 2', 'Light fighter 1', 'Fer-de-Lance 1', 'Trader 3'],
  );
});

test('calls those without a ship boids', () => {
  assert.deepEqual(nameShips([undefined, 'none']), ['Boid 1', 'Boid 2']);
});
