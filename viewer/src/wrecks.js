import * as THREE from 'three';
import { breaksUp, motionOf, piecesOf, wreckAt } from './breakup.js';
import { conditionsOf } from './cockpit.js';
import { buildPiece, reachOf } from './modular.js';
import { enlargement } from './ships.js';

// What is left of the ships whose hull gave way, in pieces that drift apart. There is a mesh for
// each piece of a design, for all wrecks of that design.
export class Wrecks {
  constructor(recording) {
    this.recording = recording;
    const designs = new Map(); // the wrecks of each
    for (const boid of recording.boids) {
      if (!breaksUp(recording, boid)) continue;
      const ship = boid.ship ?? recording.ships.get(boid.team);
      if (!designs.has(ship)) designs.set(ship, []);
      designs.get(ship).push(boid);
    }
    this.kinds = [...designs].map(([ship, boids]) => {
      const design = recording.designs.get(ship);
      const size = reachOf(design);
      const pieces = piecesOf(design).map((piece, index) => {
        const { geometry, colour, place } = buildPiece(
          design[piece.part], design, piece.from, piece.to,
        );
        const mesh = new THREE.InstancedMesh(
          geometry, new THREE.MeshStandardMaterial({ color: colour, roughness: 0.6 }), boids.length,
        );
        mesh.setColorAt(0, new THREE.Color()); // makes room for the colours
        mesh.frustumCulled = false;
        return {
          part: piece.part, mesh, place: ahead(place),
          motions: boids.map((boid) => {
            const { drift, axis, spin } = motionOf(boid.id, index, place, size);
            return { drift: ahead(drift), axis: ahead(axis), spin };
          }),
        };
      });
      const conditions = boids.map((boid) => {
        const time = recording.times[boid.last + 1];
        return conditionsOf(recording, boid, design, boid.last, time);
      });
      return { boids, pieces, conditions };
    });
    this.meshes = this.kinds.flatMap(({ pieces }) => pieces.map(({ mesh }) => mesh));
  }

  update(time, camera, metresPerPixel) {
    const matrix = new THREE.Matrix4();
    const offset = new THREE.Vector3();
    const turn = new THREE.Quaternion();
    const scale = new THREE.Vector3();
    const local = new THREE.Matrix4();
    const colour = new THREE.Color();
    for (const { boids, pieces, conditions } of this.kinds) {
      for (const { mesh } of pieces) mesh.count = 0;
      boids.forEach((boid, index) => {
        const wreck = wreckAt(this.recording, boid, time);
        if (!wreck || wreck.size === 0) return;
        const position = new THREE.Vector3(...wreck.position);
        const forward = new THREE.Vector3(...wreck.forward).normalize();
        const left = new THREE.Vector3(...wreck.up).cross(forward).normalize();
        const up = forward.clone().cross(left);
        const enlarge = enlargement(boid, position.distanceTo(camera.position), metresPerPixel);
        matrix.makeBasis(left, up, forward)
          .scale(scale.setScalar(enlarge)).setPosition(position);
        for (const { part, mesh, place, motions } of pieces) {
          const { drift, axis, spin } = motions[index];
          local.compose(
            offset.copy(place).addScaledVector(drift, wreck.age),
            turn.setFromAxisAngle(axis, spin * wreck.age),
            scale.setScalar(wreck.size),
          );
          mesh.setMatrixAt(mesh.count, local.premultiply(matrix));
          // Damaged parts are darker, but less so than on a ship, which has lights
          mesh.setColorAt(mesh.count, colour.setScalar(0.3 + 0.7 * conditions[index][part]));
          mesh.count++;
        }
      });
      for (const { mesh } of pieces) {
        mesh.instanceMatrix.needsUpdate = true;
        mesh.instanceColor.needsUpdate = true;
      }
    }
  }

  dispose() {
    for (const mesh of this.meshes) {
      mesh.geometry.dispose();
      mesh.material.dispose();
      mesh.dispose();
    }
  }
}

// From [forward, up, right] to the directions of a drawn ship: x is left, y is up, z is forward.
const ahead = ([forward, up, right]) => new THREE.Vector3(-right, up, forward);
