// A drawing of the parts of a ship to scale, from above and from the side, with the bow at the top.
// Does not depend on React or three.js.

const WIDTH = 180; // of both views and what is between them, at most
const HEIGHT = 200;
const GAP = 14;
const LABEL = { width: 21, height: 8 }; // the room that one takes

const LABELS = {
  band_drive: 'BND', cargo: 'CGO', computer: 'CPU', drive: 'DRV', ecm: 'ECM', fuel_tank: 'FUEL',
  hangar: 'HGR', jump_drive: 'JMP', launcher: 'LCH', missile_rack: 'MSL', power_plant: 'PWR', sensors: 'SEN',
  shield_generator: 'SHD', thrusters: 'THR', weapon: 'WPN',
};

// Which way is to the right in each view: places are [ahead, above, beside].
const VIEWS = [{ name: 'above', across: 2 }, { name: 'side', across: 1 }];

const drawings = new WeakMap();

// { width, height, views }, where each view has a name, where its middle is, and its parts in the
// order to draw them: { index, kind, x, y, width, height, label }. Hulls and armour come first,
// because everything else is in or on them, and then large parts before small ones.
export function drawShip(design) {
  if (!drawings.has(design)) drawings.set(design, draw(design));
  return drawings.get(design);
}

function draw(design) {
  const range = (axis) => [
    Math.min(...design.map(({ position, extent }) => position[axis] - extent[axis])),
    Math.max(...design.map(({ position, extent }) => position[axis] + extent[axis])),
  ];
  const [stern, bow] = range(0);
  const sides = VIEWS.map(({ across }) => range(across));
  const across = sides.reduce((sum, [low, high]) => sum + high - low, 0);
  const scale = Math.min((WIDTH - GAP) / across, HEIGHT / (bow - stern));

  let left = 0;
  const views = VIEWS.map(({ name, across: axis }, i) => {
    const [low, high] = sides[i];
    const start = left;
    left += (high - low) * scale + GAP;
    const parts = design.map(({ kind, position, extent }, index) => {
      const width = 2 * extent[axis] * scale;
      const height = 2 * extent[0] * scale;
      return {
        index, kind, width, height,
        x: start + (position[axis] - extent[axis] - low) * scale,
        y: (bow - position[0] - extent[0]) * scale,
        label: width >= LABEL.width && height >= LABEL.height ? LABELS[kind] : undefined,
      };
    });
    const layer = ({ kind }) => (kind === 'hull' ? 0 : kind === 'armour' ? 1 : 2);
    parts.sort((a, b) => layer(a) - layer(b) || b.width * b.height - a.width * a.height);
    parts.forEach((part, i) => {
      if (parts.slice(i + 1).some((other) => !isSame(part, other) && hidesLabel(other, part))) part.label = undefined;
    });
    return { name, middle: start + ((high - low) * scale) / 2, parts };
  });
  return { width: left - GAP, height: (bow - stern) * scale, views };
}

const isSame = (a, b) => ['x', 'y', 'width', 'height'].every((key) => Math.abs(a[key] - b[key]) < 0.01);

// Whether a part covers some of the label in the middle of another.
const hidesLabel = (other, { x, y, width, height }) =>
  Math.abs(other.x + other.width / 2 - x - width / 2) < (other.width + LABEL.width) / 2
  && Math.abs(other.y + other.height / 2 - y - height / 2) < (other.height + LABEL.height) / 2;

// The parts of a view in the order to draw them now. Of two that hide each other completely, such as
// fuel tanks on both sides seen from the side, the one in the worst condition is on top.
export function inFront(parts, conditions) {
  const sorted = [...parts];
  for (let i = 1; i < sorted.length; i++) {
    for (let j = i; j > 0 && isSame(sorted[j - 1], sorted[j])
      && conditions[sorted[j - 1].index] < conditions[sorted[j].index]; j--) {
      [sorted[j - 1], sorted[j]] = [sorted[j], sorted[j - 1]];
    }
  }
  return sorted;
}
