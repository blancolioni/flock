import * as THREE from 'three';
import { mergeGeometries } from 'three/addons/utils/BufferGeometryUtils.js';

// Colours of the parts that show on the outside.
const COLOURS = {
  hull: '#8a939c',
  armour: '#5d6872',
  drive: '#3d4248',
  thrusters: '#a9743a',
  power_plant: '#6b5b4b',
  fuel_tank: '#c9ced2',
  weapon: '#30343a',
  missile_rack: '#7a3b32',
  sensors: '#2f6f8f',
  cargo: '#77705f',
  shield_generator: '#5b7fa8',
  hangar: '#46505a',
  band_drive: '#4f7f9f',
  launcher: '#7a3b32',
  computer: '#4a6b4f',
  jump_drive: '#6a5488',
};

const colourOf = ({ kind }) => COLOURS[kind] ?? '#808080';

// How much of its full [length, height, width] a hull has at a place from -1 at its stern to 1 at its
// bow: it is narrower towards the nose.
function narrowing(place) {
  const nose = Math.max(place, 0) ** 2;
  return [1, 1 - 0.5 * nose, 1 - 0.6 * nose];
}

// Where a turret stands: which direction it points in, as an axis of [forward, up, right] and a
// sign, how far its middle is above the box of the hull, and how far the hull is inside its box
// there. Null for a gun inside a hull.
function mountOf(weapon, parts) {
  let mount = null;
  let nearest = Infinity;
  for (const hull of parts.filter(({ kind }) => kind === 'hull')) {
    const offset = weapon.position.map((value, i) => value - hull.position[i]);
    const above = offset.map((value, i) => Math.abs(value) - hull.extent[i]);
    const outside = [0, 1, 2].filter((i) => above[i] > 0.001 * hull.extent[i]);
    if (outside.length !== 1) continue;
    const [axis] = outside;
    const gap = Math.abs(above[axis] - weapon.extent[axis]);
    if (gap < nearest) {
      nearest = gap;
      const inside = hull.extent[axis] * (1 - narrowing(offset[0] / hull.extent[0])[axis]);
      mount = { axis, sign: Math.sign(offset[axis]), above: above[axis], inside };
    }
  }
  return mount;
}

// Half a sphere that stands on the hull, around the middle of its turret. Its base goes into the
// hull, which can slope under it.
function domeOf({ extent }, { axis, sign, above, inside }) {
  const profile = [new THREE.Vector2(1, -1)];
  for (let i = 0; i <= 6; i++) {
    const angle = (i / 6) * (Math.PI / 2);
    profile.push(new THREE.Vector2(Math.cos(angle), Math.sin(angle)));
  }
  const inShip = ([forward, up, right]) => [-right, up, forward]; // as x, y and z
  const direction = inShip([0, 1, 2].map((i) => (i === axis ? sign : 0)));
  const across = Math.max(...extent.filter((_, i) => i !== axis));
  const height = Math.min(above + extent[axis], across);
  const size = extent.map((value, i) => (i === axis ? height : value));
  return new THREE.LatheGeometry(profile, 16)
    .applyQuaternion(new THREE.Quaternion().setFromUnitVectors(
      new THREE.Vector3(0, 1, 0), new THREE.Vector3(...direction)))
    .scale(size[2], size[1], size[0])
    .translate(...direction.map((value) => -value * (above + inside)));
}

// The shape of a part in the ship's own directions, where x is left, y is up and
// z is forward. The simulator has forward, up and right. Of a hull or armour it can also be the
// piece between two places, from -1 at its stern to 1 at its bow. `parts` is the whole ship.
function shapeOf(part, parts, from = -1, to = 1) {
  const { kind, extent: [length, height, width] } = part;
  const size = [2 * width, 2 * height, 2 * length];
  switch (kind) {
    case 'hull':
    case 'armour': { // narrower towards the nose
      const box = new THREE.BoxGeometry(2 * width, 2 * height, (to - from) * length, 1, 1, 4)
        .translate(0, 0, ((from + to) / 2) * length);
      const at = box.getAttribute('position');
      for (let i = 0; i < at.count; i++) {
        const [, high, wide] = narrowing(at.getZ(i) / length);
        at.setX(i, at.getX(i) * wide);
        at.setY(i, at.getY(i) * high);
      }
      return box;
    }
    case 'drive': // wider at the back
      return new THREE.CylinderGeometry(0.75, 1, 2, 16)
        .rotateX(Math.PI / 2).scale(width, height, length);
    case 'band_drive': // a ring around the hull
      return new THREE.CylinderGeometry(1, 1, 2, 24)
        .rotateX(Math.PI / 2).scale(width, height, length);
    case 'fuel_tank':
      return new THREE.CapsuleGeometry(1, 1.2, 6, 12)
        .rotateX(Math.PI / 2).scale(width, height, length / 1.6);
    case 'weapon': {
      const mount = mountOf(part, parts);
      return mount
        ? domeOf(part, mount)
        : new THREE.SphereGeometry(1, 14, 10).scale(width, height, length);
    }
    case 'sensors':
      return new THREE.SphereGeometry(1, 14, 10).scale(width, height, length);
    default:
      return new THREE.BoxGeometry(...size);
  }
}

// A piece of a part of a ship, as for shapeOf, around its own middle: its shape, its colour, and the
// place [forward, up, right] of that middle in the ship.
export function buildPiece(part, parts, from, to) {
  const [forward, up, right] = part.position;
  const middle = ((from + to) / 2) * part.extent[0];
  const geometry = shapeOf(part, parts, from, to).toNonIndexed().translate(0, 0, -middle);
  geometry.computeVertexNormals(); // flat faces
  return { geometry, colour: colourOf(part), place: [forward + middle, up, right] };
}

// The distance from the centre of a ship to its furthest corner.
export const reachOf = (parts) => Math.max(...parts.map(({ position, extent }) =>
  Math.hypot(...position.map((value, i) => Math.abs(value) + extent[i]))));

// A ship made from parts, facing +z, with the distance from its centre to its
// furthest corner, and the nozzles of its drives. All in metres. The attribute
// `part` says which part each corner belongs to.
export function buildModularShip(parts) {
  const shapes = parts.map((part, index) => {
    const [forward, up, right] = part.position;
    const shape = shapeOf(part, parts).toNonIndexed().translate(-right, up, forward);
    shape.deleteAttribute('uv');
    shape.computeVertexNormals(); // flat faces
    const { r, g, b } = new THREE.Color(colourOf(part));
    const count = shape.getAttribute('position').count;
    const colours = Float32Array.from({ length: 3 * count }, (_, i) => [r, g, b][i % 3]);
    shape.setAttribute('color', new THREE.BufferAttribute(colours, 3));
    shape.setAttribute('part', new THREE.BufferAttribute(new Float32Array(count).fill(index), 1));
    return shape;
  });
  return {
    geometry: mergeGeometries(shapes),
    reach: reachOf(parts),
    exhausts: parts.flatMap(
      ({ kind, position: [forward, up, right], extent: [length, height, width] }, part) =>
        (kind === 'drive' ? [{
          position: [-right, up, forward - length], radius: [0.8 * width, 0.8 * height], part,
        }] : []),
    ),
  };
}
