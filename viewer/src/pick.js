import * as THREE from 'three';

const NEAR_MISS = 10; // how far from a ship a click still chooses it, in pixels

// The boid drawn at a point of the view, in pixels from its top left corner, or null. A ship
// under the point comes first, then the nearest one close to it, as distant ships are tiny.
// Fleets are { boids, mesh }, with an instance for each boid that has no size while the boid
// does not exist. Rocks are { position, radius }, and hide what is behind them.
export function pickBoid({ x, y, width, height, camera, fleets, rocks }) {
  const caster = new THREE.Raycaster();
  caster.setFromCamera(
    new THREE.Vector2((2 * x) / width - 1, 1 - (2 * y) / height), camera,
  );
  let chosen = null;
  let distance = Infinity;
  for (const { boids, mesh } of fleets) {
    mesh.boundingSphere = null; // it is out of date, as the ships have moved
    for (const hit of caster.intersectObject(mesh, false)) {
      if (hit.distance < distance && !isHidden(hit.point, camera, rocks)) {
        chosen = boids[hit.instanceId];
        distance = hit.distance;
      }
    }
  }
  if (chosen) return chosen;

  const matrix = new THREE.Matrix4();
  const position = new THREE.Vector3();
  const onScreen = new THREE.Vector3();
  let miss = NEAR_MISS;
  for (const { boids, mesh } of fleets) {
    boids.forEach((boid, index) => {
      mesh.getMatrixAt(index, matrix);
      if (matrix.getMaxScaleOnAxis() === 0) return;
      position.setFromMatrixPosition(matrix);
      onScreen.copy(position).project(camera);
      if (Math.abs(onScreen.z) > 1) return; // behind the camera
      const away = Math.hypot(
        ((onScreen.x + 1) / 2) * width - x, ((1 - onScreen.y) / 2) * height - y,
      );
      if (away <= miss && !isHidden(position, camera, rocks)) {
        chosen = boid;
        miss = away;
      }
    });
  }
  return chosen;
}

function isHidden(point, camera, rocks) {
  const sight = new THREE.Line3(camera.position, point);
  const nearest = new THREE.Vector3();
  return rocks.some(({ position, radius }) => {
    sight.closestPointToPoint(position, true, nearest);
    return nearest.distanceTo(position) < radius;
  });
}
