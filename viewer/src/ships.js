import * as THREE from 'three';
import { buildModularShip } from './modular.js';
import { designName } from './names.js';
import { parseOoliteModel } from './oolite.js';
import cobraModel from './assets/oolite/oolite_cobra3.dat?raw';
import cobraHull from './assets/oolite/oolite_cobra3_diffuse.png';
import cobraGun from './assets/oolite/oolite_cobra3_subents.png';
import ferDeLanceModel from './assets/oolite/oolite_ferdelance.dat?raw';
import ferDeLanceHull from './assets/oolite/oolite_ferdelance_diffuse.png';
import ferDeLanceEngine from './assets/oolite/oolite_ferdelance_subents.png';
import viperModel from './assets/oolite/oolite_viper.dat?raw';
import viperHull from './assets/oolite/oolite_viper_diffuse.png';
import thargoidModel from './assets/oolite/oolite_thargoid.dat?raw';
import thargoidHull from './assets/oolite/oolite_thargoid_diffuse.png';
import missileModel from './assets/oolite/oolite_missile.dat?raw';
import missileHull from './assets/oolite/oolite_missile_diffuse.png';
import thargonModel from './assets/oolite/oolite_thargon.dat?raw';
import thargonHull from './assets/oolite/oolite_thargon_diffuse.png';

const WARM = [0.9926, 0.9686, 0.7325];
const COOL = [0.7325, 0.9686, 0.9926];

// The materials and exhausts come from Oolite's shipdata.plist. `lights` is
// the colour of a material's lights, where the texture's alpha channel says
// where they are. An exhaust is a position (x, y, z) and a size (x, y).
const SHIPS = [
  {
    id: 'cobra',
    name: 'Cobra Mark III',
    model: cobraModel,
    materials: {
      Hull: { texture: cobraHull, lights: WARM },
      Gun: { texture: cobraGun },
    },
    exhausts: [
      [10.7601, 6.3008, -33.8587, 6.3, 5.6],
      [-10.7601, 6.3008, -33.8587, 6.3, 5.6],
    ],
  },
  {
    id: 'fer_de_lance',
    name: 'Fer-de-Lance',
    model: ferDeLanceModel,
    materials: {
      Hull: { texture: ferDeLanceHull, lights: WARM },
      Engine: { texture: ferDeLanceEngine, lights: COOL },
    },
    exhausts: [[0, 1.5, -40.8519, 3.2, 3.5]],
  },
  {
    id: 'viper',
    name: 'Viper',
    model: viperModel,
    materials: {
      Hull: { texture: viperHull, lights: WARM },
      Engine: { texture: viperHull, lights: COOL },
    },
    exhausts: [
      [11.5223, -0.0416, -26.249, 4, 4],
      [-11.5223, -0.0416, -26.249, 4, 4],
    ],
  },
  {
    id: 'thargoid',
    name: 'Thargoid',
    model: thargoidModel,
    materials: { Hull: { texture: thargoidHull, lights: [0.965, 0.656, 0.242] } },
    exhausts: [], // Thargoids do not need them
  },
];

// Launched during a battle, so no team starts with them.
const MISSILE = {
  id: 'missile',
  name: 'Missile',
  model: missileModel,
  materials: { Hull: { texture: missileHull, lights: [1, 0.1, 0] } },
  exhausts: [[0, 0.32581, -9.87154, 2, 2]],
};
const THARGON = {
  id: 'thargon',
  name: 'Thargon',
  model: thargonModel,
  materials: { Hull: { texture: thargonHull, lights: [0.6, 0.9, 0.8] } },
  exhausts: [],
};

// Unless the file names its ship, team 1 flies the first one, and so on. After
// the last ship, start again.
const shipOf = (team, id) =>
  [...SHIPS, THARGON, MISSILE].find((ship) => ship.id === id) ?? SHIPS[(team - 1) % SHIPS.length];

export const shipName = (team, id) => {
  const ship = shipOf(team, id);
  return id === undefined || ship.id === id
    ? ship.name : designName(id);
};

// The ship that a team flies, facing +z, with a longest side of one unit.
// `highlight` is the team's colour: change it to repaint the whole team.
// `reach` is the distance from its centre to its furthest point. `designs` has
// the parts of each ship that is made from them.
export const FREE_SIZE = 2; // metres, along the longest side, for boids without a ship
const TYPICAL_SHIP_SIZE = 4;
const TYPICAL_MISSILE_SIZE = 1.6; // so that distant ones look smaller than ships
// Distant boids are enlarged to stay visible. One of typical size gets this many
// pixels, and others keep their size relative to it.
const MIN_BOID_PIXELS = 14;

// The simulator counts smaller ships as spheres, and larger ones have a length and sides.
export const isLarge = (boid) => boid.radius > 6;

// How much larger than it is to draw a boid at this distance from the camera.
export function enlargement(boid, distance, metresPerPixel) {
  const typical = boid.ship === 'missile' ? TYPICAL_MISSILE_SIZE
    : isLarge(boid) ? 2 * boid.radius
      : boid.radius ? TYPICAL_SHIP_SIZE : FREE_SIZE;
  return Math.max(1, (MIN_BOID_PIXELS * metresPerPixel * distance) / typical);
}

// How many parts of a ship can look damaged: two in each number of six attributes. WebGL
// does not have room for more attributes than that.
export const MAX_PARTS = 48;
const STEPS = 255; // of condition

// Two conditions from 0 to 1 as one number. Only a broken part gets a zero.
export function packConditions(first = 1, second = 1) {
  const whole = (value) => (value > 0 ? Math.max(1, Math.round(value * STEPS)) : 0);
  return whole(first) * (STEPS + 1) + whole(second);
}

export function createShip(team, id, designs) {
  if (designs.has(id)) return createModularShip(designs.get(id));
  const ship = shipOf(team, id);
  const model = parseOoliteModel(ship.model);
  const geometry = new THREE.BufferGeometry();
  const set = (name, values, size) =>
    geometry.setAttribute(name, new THREE.Float32BufferAttribute(values, size));
  set('position', model.positions, 3);
  set('normal', model.normals, 3);
  set('uv', model.uvs, 2);
  model.groups.forEach(({ start, count }, i) => geometry.addGroup(start, count, i));
  geometry.computeBoundingBox();
  const size = geometry.boundingBox.getSize(new THREE.Vector3());
  const scale = 1 / Math.max(size.x, size.y, size.z);
  geometry.scale(scale, scale, scale);
  let reach = 0;
  for (let i = 0; i < model.positions.length; i += 3) {
    reach = Math.max(reach, scale * Math.hypot(...model.positions.slice(i, i + 3)));
  }

  const highlight = new THREE.Color();
  return {
    geometry,
    reach,
    highlight,
    materials: model.groups.map(({ name }) => paint(ship.materials[name], highlight)),
    nozzles: ship.exhausts.map((exhaust) => {
      const [x, y, z, width, height] = exhaust.map((value) => value * scale);
      return { position: [-x, y, z], radius: [width, height] };
    }),
  };
}

function createModularShip(parts) {
  const { geometry, reach, exhausts } = buildModularShip(parts);
  geometry.computeBoundingBox();
  const size = geometry.boundingBox.getSize(new THREE.Vector3());
  const scale = 1 / Math.max(size.x, size.y, size.z);
  geometry.scale(scale, scale, scale);
  const count = geometry.getAttribute('position').count;
  geometry.addGroup(0, count, 0);
  const highlight = new THREE.Color();
  return {
    geometry,
    partCount: Math.min(parts.length, MAX_PARTS),
    reach: reach * scale,
    highlight,
    materials: [paint({}, highlight)],
    nozzles: exhausts.map(({ position, radius, part }) => ({
      part,
      position: position.map((value) => value * scale),
      radius: radius.map((value) => value * scale),
    })),
  };
}

// Oolite's own paint and lights, with the edges of the ship lit in the team's
// colour. Ships too far away to see any detail get more of that colour. The
// colour turns to red when a ship is alarmed, which needs the attribute `alarm`:
// from 0 to 1, or -1 to turn off all lights of a dead ship. Without a texture,
// the ship is made from parts, and the paint is in the geometry's colours. Its
// attributes `conditions0` to `conditions5` have the condition of each part, packed
// in pairs. Damaged parts get darker, and broken ones are black and smoulder.
function paint({ texture, lights = [0, 0, 0] }, highlight) {
  let map = null;
  if (texture) {
    map = new THREE.TextureLoader().load(texture);
    map.colorSpace = THREE.SRGBColorSpace;
    map.flipY = false; // Oolite measures v from the top
    map.anisotropy = 8;
  }
  const material = new THREE.MeshStandardMaterial({ map, vertexColors: !map, roughness: 0.6 });
  const inParts = !map;
  material.onBeforeCompile = (shader) => {
    shader.uniforms.highlight = { value: highlight };
    shader.uniforms.lights = { value: new THREE.Color(...lights) };
    shader.vertexShader = shader.vertexShader
      .replace('#include <common>', '#include <common>\nattribute float alarm;\nvarying float vFar;\nvarying float vAlarm;'
        + (inParts ? `
        attribute float part;
        attribute vec4 conditions0, conditions1, conditions2, conditions3, conditions4, conditions5;
        varying float vCondition;` : ''))
      .replace(
        '#include <fog_vertex>',
        `#include <fog_vertex>
        vAlarm = alarm;
        ${inParts ? `
        int index = int(part + 0.5);
        int pair = index / 2;
        vec4 four = pair < 4 ? conditions0 : pair < 8 ? conditions1
          : pair < 12 ? conditions2 : pair < 16 ? conditions3
          : pair < 20 ? conditions4 : conditions5;
        float both = floor(four[pair % 4] + 0.5);
        float first = floor(both / ${STEPS + 1}.0);
        vCondition = index >= ${MAX_PARTS} ? 1.0
          : (index % 2 == 0 ? first : both - first * ${STEPS + 1}.0) / ${STEPS}.0;` : ''}
        // The ship's size over its distance
        vFar = 1.0 - smoothstep(
          0.025, 0.1, length(instanceMatrix[0].xyz) / max(-mvPosition.z, 1e-6));`,
      );
    shader.fragmentShader = shader.fragmentShader
      .replace(
        '#include <common>',
        `#include <common>
        uniform vec3 highlight;
        uniform vec3 lights;
        varying float vFar;
        varying float vAlarm;
        ${inParts ? 'varying float vCondition;' : 'const float vCondition = 1.0;'}`,
      )
      .replace(
        '#include <map_fragment>',
        `#include <map_fragment>
        float lit = diffuseColor.a;
        ${map ? 'diffuseColor.rgb *= 2.0; // made for brighter light than ours' : ''}
        diffuseColor.rgb *= 0.1 + 0.9 * vCondition;`,
      )
      .replace(
        '#include <emissivemap_fragment>',
        `#include <emissivemap_fragment>
        float edge = 1.0 - saturate(dot(normalize(vViewPosition), normal));
        float alarmed = max(vAlarm, 0.0);
        totalEmissiveRadiance += vAlarm < -0.5 ? vec3(0.1 * vFar)
          : 0.4 * lights * lit // leaves room for the exhausts
            + mix(highlight, vec3(1.0, 0.05, 0.03), alarmed)
              * (0.9 * pow(edge, 5.0 - 3.0 * alarmed) + (0.4 + 0.4 * alarmed) * vFar);
        if (vCondition < 0.001) {
          totalEmissiveRadiance = mix(vec3(0.035, 0.006, 0.0), totalEmissiveRadiance, vFar);
        }`,
      );
  };
  return material;
}
