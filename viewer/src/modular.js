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

// The shape of a part in the ship's own directions, where x is left, y is up and
// z is forward. The simulator has forward, up and right. Of a hull or armour it can also be the
// piece between two places, from -1 at its stern to 1 at its bow.
function shapeOf({ kind, extent: [length, height, width] }, from = -1, to = 1) {
  const size = [2 * width, 2 * height, 2 * length];
  switch (kind) {
    case 'hull':
    case 'armour': { // narrower towards the nose
      const box = new THREE.BoxGeometry(2 * width, 2 * height, (to - from) * length, 1, 1, 4)
        .translate(0, 0, ((from + to) / 2) * length);
      const at = box.getAttribute('position');
      for (let i = 0; i < at.count; i++) {
        const nose = Math.max(at.getZ(i) / length, 0) ** 2;
        at.setX(i, at.getX(i) * (1 - 0.6 * nose));
        at.setY(i, at.getY(i) * (1 - 0.5 * nose));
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
    case 'weapon':
    case 'sensors':
      return new THREE.SphereGeometry(1, 14, 10).scale(width, height, length);
    default:
      return new THREE.BoxGeometry(...size);
  }
}

// A piece of a part, as for shapeOf, around its own middle: its shape, its colour, and the
// place [forward, up, right] of that middle in the ship.
export function buildPiece(part, from, to) {
  const [forward, up, right] = part.position;
  const middle = ((from + to) / 2) * part.extent[0];
  const geometry = shapeOf(part, from, to).toNonIndexed().translate(0, 0, -middle);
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
    const shape = shapeOf(part).toNonIndexed().translate(-right, up, forward);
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
