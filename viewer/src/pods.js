import * as THREE from 'three';
import { sampleTrack } from './recording.js';

const LENGTH = 5; // metres, for ten missiles
const HEIGHT = 1.8;
const WIDTH = 1.6;
const TETHER_RADIUS = 0.08;
const DRIFT_TIME = 30; // seconds that an empty pod can still be seen
const SHRINK_TIME = 3; // at the end of that
const POD_COLOUR = '#a9b0ba';
const TETHER_COLOUR = '#5d6673';

// Where a ship tows pod `number`, from 1, as [ahead, above, beside] from its centre.
// This is where the simulator launches the missiles from.
export const podPlace = (radius, number) => [
  -(radius + 8 + 6 * Math.floor((number - 1) / 2)), 0, number % 2 ? -4 : 4,
];

// The missile pods that ships tow behind them. Empty ones are left behind, unless an
// explosion destroyed them first.
export class Pods {
  constructor({ boids, times, blasts }) {
    this.times = times;
    this.broken = new Set(
      blasts.filter(({ kind }) => kind === 'pod').map(({ ship, pod }) => `${ship} ${pod}`),
    );
    this.boids = boids.filter((boid) => boid.pods);
    const count = Math.max(1, this.boids.reduce((sum, { pods }) => sum + new Set(pods.flat()).size, 0));
    const pod = new THREE.BoxGeometry(WIDTH, HEIGHT, LENGTH);
    const tether = new THREE.CylinderGeometry(TETHER_RADIUS, TETHER_RADIUS, 1, 5, 1, true);
    tether.translate(0, 0.5, 0).rotateX(Math.PI / 2); // from the origin to +z
    [this.pods, this.tethers] = [[pod, POD_COLOUR], [tether, TETHER_COLOUR]].map(
      ([geometry, color]) => {
        const mesh = new THREE.InstancedMesh(
          geometry, new THREE.MeshStandardMaterial({ color, roughness: 0.6, metalness: 0.3 }), count,
        );
        mesh.frustumCulled = false;
        return mesh;
      },
    );
    this.meshes = [this.pods, this.tethers];
    this.dropped = this.boids.map((boid) => this.findDrops(boid));
  }

  // When a ship lets go of each of its pods, and its place and velocity then. Leaves out
  // pods that were destroyed, also with the ship.
  findDrops(boid) {
    const { id, pods, last } = boid;
    const drops = [];
    for (let frame = 1; frame <= last; frame++) {
      const gone = pods[frame - 1].filter(
        (number) => !pods[frame].includes(number) && !this.broken.has(`${id} ${number}`),
      );
      if (!gone.length) continue;
      const time = this.times[frame];
      const state = { position: [], velocity: [], forward: [], up: [] };
      sampleTrack(boid, this.times, time, state);
      const forward = new THREE.Vector3(...state.forward).normalize();
      const left = new THREE.Vector3(...state.up).cross(forward).normalize();
      const at = {
        position: new THREE.Vector3(...state.position), forward, left,
        up: forward.clone().cross(left), enlarge: 1,
      };
      const velocity = new THREE.Vector3(...state.velocity);
      drops.push(...gone.map((number) => ({ number, time, velocity, at })));
    }
    return drops;
  }

  // `place` is as for Bands.
  update(time, frame, place) {
    this.pods.count = 0;
    this.tethers.count = 0;
    this.boids.forEach((boid, index) => {
      const towed = boid.pods[frame];
      const at = towed.length > 0 && place(boid);
      if (at) for (const number of towed) this.draw(boid, number, at, at.enlarge, true);
      for (const { number, time: start, velocity, at: from } of this.dropped[index]) {
        const age = time - start;
        if (age < 0 || age >= DRIFT_TIME) continue;
        const position = from.position.clone().addScaledVector(velocity, age);
        const size = Math.min(1, (DRIFT_TIME - age) / SHRINK_TIME);
        this.draw(boid, number, { ...from, position }, size, false);
      }
    });
    for (const mesh of this.meshes) mesh.instanceMatrix.needsUpdate = true;
  }

  draw({ radius }, number, { position, left, up, forward, enlarge }, size, towed) {
    const [ahead, above, beside] = podPlace(radius, number);
    const point = (x, y, z) => position.clone()
      .addScaledVector(forward, x * enlarge)
      .addScaledVector(up, y * enlarge)
      .addScaledVector(left, -z * enlarge);
    const pod = point(ahead, above, beside);
    const matrix = new THREE.Matrix4().makeBasis(left, up, forward)
      .scale(new THREE.Vector3().setScalar(Math.max(size, 1e-3))).setPosition(pod);
    this.pods.setMatrixAt(this.pods.count++, matrix);
    if (!towed) return;
    const object = new THREE.Object3D();
    object.position.copy(point(-0.9 * radius, 0, 0));
    object.lookAt(pod);
    object.scale.set(enlarge, enlarge, object.position.distanceTo(pod));
    object.updateMatrix();
    this.tethers.setMatrixAt(this.tethers.count++, object.matrix);
  }

  dispose() {
    for (const mesh of this.meshes) {
      mesh.geometry.dispose();
      mesh.material.dispose();
      mesh.dispose();
    }
  }
}
