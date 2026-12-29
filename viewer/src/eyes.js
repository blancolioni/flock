import * as THREE from 'three';

const FORWARD = 0.25; // how far from the middle a pilot sits, compared with the length
const CLEARANCE = 0.03; // above the ship, compared with its length
const SAMPLES = 24;

// Places for the pilot's eyes on a ship that does not say where they are, for each way to
// look: on top, high enough to look over everything on that side. To look back it is further
// back. As [ahead, above, beside], for a geometry that faces +z and has its left at +x.
export function findEyes(geometry) {
  const { min, max } = new THREE.Box3().setFromBufferAttribute(geometry.getAttribute('position'));
  const length = max.z - min.z;
  const middle = (min.z + max.z) / 2;
  const front = middle + FORWARD * length;
  const back = middle - FORWARD * length;
  const mesh = new THREE.Mesh(geometry, new THREE.MeshBasicMaterial({ side: THREE.DoubleSide }));
  const caster = new THREE.Raycaster();
  const down = new THREE.Vector3(0, -1, 0);
  const over = (z, toX, toZ) => {
    let top = 0;
    for (let i = 0; i <= SAMPLES; i++) {
      const share = i / SAMPLES;
      caster.set(new THREE.Vector3(toX * share, max.y + 1, z + (toZ - z) * share), down);
      const [hit] = caster.intersectObject(mesh, false);
      if (hit) top = Math.max(top, hit.point.y);
    }
    return [z, top + CLEARANCE * length, 0];
  };
  return {
    ahead: over(front, 0, max.z),
    left: over(front, max.x, front),
    right: over(front, min.x, front),
    back: over(back, 0, min.z),
  };
}
