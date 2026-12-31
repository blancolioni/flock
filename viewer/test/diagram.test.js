import { test } from 'node:test';
import assert from 'node:assert/strict';
import { drawShip, inFront } from '../src/diagram.js';

const part = (kind, position, extent) => ({ kind, position, extent });
// 20 long, 6 wide and 4 high, with a turret on top
const design = [
  part('computer', [0, 0, 0], [0.2, 0.2, 0.2]),
  part('fuel_tank', [-5, 0, -1.5], [3, 1, 1]),
  part('fuel_tank', [-5, 0, 1.5], [3, 1, 1]),
  part('hull', [0, 0, 0], [10, 2, 3]),
  part('weapon', [6, 3, 0], [1, 1, 1]),
];
const drawing = drawShip(design);
const find = (view, index) => drawing.views[view].parts.find((p) => p.index === index);

test('draws both views to one scale, in the room that there is', () => {
  const [above, side] = [find(0, 3), find(1, 3)];
  assert.ok(drawing.width <= 180 && drawing.height <= 200);
  const scale = above.height / 20;
  assert.ok(Math.abs(above.width - 6 * scale) < 1e-9 && Math.abs(side.width - 4 * scale) < 1e-9);
  assert.ok(side.x > above.x + above.width);
  for (const { parts } of drawing.views) {
    for (const { x, y, width, height } of parts) {
      assert.ok(x > -1e-9 && y > -1e-9 && x + width < drawing.width + 1e-9 && y + height < drawing.height + 1e-9);
    }
  }
});

test('has the bow at the top, right on the right, and up on the right from the side', () => {
  assert.ok(find(0, 4).y < find(0, 1).y); // the weapon is ahead of the tanks
  assert.ok(find(0, 1).x < find(0, 2).x);
  assert.ok(find(1, 4).x >= find(1, 3).x + find(1, 3).width - 1e-9); // on top of the hull
});

test('draws the hull first and small parts last', () => {
  const order = drawing.views[0].parts.map(({ index }) => index);
  assert.equal(order[0], 3);
  assert.equal(order.at(-1), 0);
});

test('only labels parts with room for it', () => {
  assert.equal(find(0, 0).label, undefined);
  const large = drawShip([part('hull', [0, 0, 0], [2, 1, 1]), part('drive', [0, 0, 0], [1, 1, 1])]);
  assert.equal(large.views[0].parts[1].label, 'DRV');
  assert.equal(large.views[0].parts[0].label, undefined);
  const covered = drawShip([part('drive', [0, 0, 0], [2, 1, 1]), part('computer', [0, 1.2, 0], [0.2, 0.2, 0.2])]);
  assert.equal(covered.views[0].parts[0].label, undefined); // under the computer
  assert.equal(covered.views[1].parts[0].label, 'DRV'); // which is beside it here
});

test('puts the worst of parts that hide each other in front', () => {
  const tanks = (conditions) => inFront(drawing.views[1].parts, conditions)
    .filter(({ kind }) => kind === 'fuel_tank').map(({ index }) => index);
  assert.equal(tanks([1, 0.2, 1, 1, 1]).at(-1), 1);
  assert.equal(tanks([1, 1, 0.2, 1, 1]).at(-1), 2);
});
