import * as THREE from 'three';
import { parseOoliteModel } from './oolite.js';
import modelText from './assets/oolite/oolite_cobra3.dat?raw';
import hullUrl from './assets/oolite/oolite_cobra3_diffuse.png';
import gunUrl from './assets/oolite/oolite_cobra3_subents.png';

// Position (x, y, z) and size (x, y), from the ship's entry in Oolite's
// shipdata.plist
const EXHAUSTS = [
  [10.7601, 6.3008, -33.8587, 6.3, 5.6],
  [-10.7601, 6.3008, -33.8587, 6.3, 5.6],
];

const TEXTURES = { Hull: hullUrl, Gun: gunUrl };

// A Cobra Mark III, one unit wide and facing +z, with its materials and the
// nozzles of its engines.
export function createCobra() {
  const model = parseOoliteModel(modelText);
  const geometry = new THREE.BufferGeometry();
  const set = (name, values, size) =>
    geometry.setAttribute(name, new THREE.Float32BufferAttribute(values, size));
  set('position', model.positions, 3);
  set('normal', model.normals, 3);
  set('uv', model.uvs, 2);
  model.groups.forEach(({ start, count }, i) => geometry.addGroup(start, count, i));
  geometry.computeBoundingBox();
  const { min, max } = geometry.boundingBox;
  const scale = 1 / (max.x - min.x);
  geometry.scale(scale, scale, scale);
  return {
    geometry,
    materials: model.groups.map(({ name }) => paint(TEXTURES[name])),
    nozzles: EXHAUSTS.map((exhaust) => {
      const [x, y, z, width, height] = exhaust.map((value) => value * scale);
      return { position: [-x, y, z], radius: [width, height] };
    }),
  };
}

// Uses only the brightness of the texture, so that the instance colour
// decides the colour of the ship. The textures are dark, so brighten them.
function paint(url) {
  const map = new THREE.TextureLoader().load(url);
  map.colorSpace = THREE.SRGBColorSpace;
  map.flipY = false; // Oolite measures v from the top
  map.anisotropy = 8;
  const material = new THREE.MeshStandardMaterial({ map, roughness: 0.6 });
  material.onBeforeCompile = (shader) => {
    shader.fragmentShader = shader.fragmentShader.replace(
      '#include <map_fragment>',
      `#include <map_fragment>
      diffuseColor.rgb = vec3(min(
        10.0 * dot(diffuseColor.rgb, vec3(0.2126, 0.7152, 0.0722)), 1.5));`,
    );
  };
  return material;
}
