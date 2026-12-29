import * as THREE from 'three';
import { findExplosions, nearestFrame, sampleTrack } from './recording.js';
import { enlargement } from './ships.js';

const BEAM_RADIUS = 0.06; // metres
const MIN_BEAM_PIXELS = 1.5; // width of distant beams
const EXPLOSION_TIME = 1.5; // seconds
const MIN_EXPLOSION_PIXELS = 30;
const BLAST_SIZES = { explosion: 2, puff: 0.4 }; // compared with a ship that explodes
const PULSE_TIME = 1; // seconds that ECM takes to spread

const beamMaterial = () =>
  new THREE.MeshBasicMaterial({
    transparent: true,
    depthWrite: false,
    blending: THREE.AdditiveBlending,
  });

// Brightest in the middle, and fading out towards the edge from every side.
const fireMaterial = () =>
  new THREE.ShaderMaterial({
    transparent: true,
    depthWrite: false,
    blending: THREE.AdditiveBlending,
    vertexShader: /* glsl */ `
      #include <common>
      #include <logdepthbuf_pars_vertex>
      varying vec3 vColour;
      varying vec3 vNormal;
      varying vec3 vToEye;
      void main() {
        vec4 place = modelViewMatrix * instanceMatrix * vec4(position, 1.0);
        vColour = instanceColor;
        vNormal = mat3(modelViewMatrix) * normal; // scaled equally on all axes
        vToEye = -place.xyz;
        gl_Position = projectionMatrix * place;
        #include <logdepthbuf_vertex>
      }`,
    fragmentShader: /* glsl */ `
      #include <common>
      #include <logdepthbuf_pars_fragment>
      varying vec3 vColour;
      varying vec3 vNormal;
      varying vec3 vToEye;
      void main() {
        #include <logdepthbuf_fragment>
        float depth = max(dot(normalize(vNormal), normalize(vToEye)), 0.0);
        gl_FragColor = vec4(vColour * depth * depth * 1.5, 1.0);
        #include <colorspace_fragment>
      }`,
  });

// Laser beams and explosions. Does nothing for a recording without a battle.
export class Fight {
  constructor(recording) {
    this.recording = recording;
    this.boids = new Map(recording.boids.map((boid) => [boid.id, boid]));
    this.explosions = findExplosions(recording).map((e) => ({ ...e, pixels: MIN_EXPLOSION_PIXELS }));
    for (const { kind, time, position } of recording.blasts) {
      const size = BLAST_SIZES[kind];
      if (!size) continue;
      this.explosions.push({ time, position, size, pixels: MIN_EXPLOSION_PIXELS * size / 2 });
    }
    this.pulses = recording.blasts.filter((blast) => blast.kind === 'ecm');

    const most = Math.max(1, ...recording.shots.map((shots) => shots.length));
    const beam = new THREE.CylinderGeometry(1, 1, 1, 6, 1, true);
    beam.translate(0, 0.5, 0).rotateX(Math.PI / 2); // from the origin to +z
    this.beams = this.instances(beam, beamMaterial(), most);
    this.fireballs = this.instances(
      new THREE.SphereGeometry(1, 20, 14), fireMaterial(),
      Math.max(1, this.explosions.length),
    );
    this.rings = this.instances(
      new THREE.SphereGeometry(1, 32, 16),
      new THREE.MeshBasicMaterial({
        transparent: true, opacity: 0.15, wireframe: true, depthWrite: false,
        blending: THREE.AdditiveBlending,
      }),
      Math.max(1, this.pulses.length),
    );
    this.meshes = [this.beams, this.fireballs, this.rings];
    this.state = { position: [0, 0, 0], velocity: [0, 0, 0], forward: [0, 0, 1], up: [0, 1, 0] };
    this.colours = new Map(); // of each team
  }

  instances(geometry, material, count) {
    const mesh = new THREE.InstancedMesh(geometry, material, count);
    mesh.setColorAt(0, new THREE.Color()); // makes room for the colours
    mesh.frustumCulled = false;
    return mesh;
  }

  setTeamColours(colours) {
    for (const [team, colour] of Object.entries(colours)) {
      this.colours.set(
        Number(team), new THREE.Color(colour).lerp(new THREE.Color('#ffffff'), 0.25),
      );
    }
  }

  // Where a boid is now, or null if it does not exist.
  locate(id, time) {
    const boid = this.boids.get(id);
    return boid && sampleTrack(boid, this.recording.times, time, this.state)
      ? new THREE.Vector3(...this.state.position)
      : null;
  }

  // Where a weapon is on a ship at `centre`, which locate has just found. `from` is
  // [forward, up, right] from the centre of the ship, as in the file.
  mount(id, centre, [ahead, above, beside], camera, metresPerPixel) {
    const scale = enlargement(
      this.boids.get(id), centre.distanceTo(camera.position), metresPerPixel,
    );
    const forward = new THREE.Vector3(...this.state.forward).normalize();
    const right = forward.clone().cross(new THREE.Vector3(...this.state.up)).normalize();
    const up = right.clone().cross(forward);
    return centre.clone()
      .addScaledVector(forward, scale * ahead)
      .addScaledVector(up, scale * above)
      .addScaledVector(right, scale * beside);
  }

  update(time, camera, metresPerPixel) {
    this.updateBeams(time, camera, metresPerPixel);
    this.updateFireballs(time, camera, metresPerPixel);
    this.updatePulses(time);
    for (const mesh of this.meshes) {
      mesh.instanceMatrix.needsUpdate = true;
      mesh.instanceColor.needsUpdate = true;
    }
  }

  // Each beam starts at the weapon that fires it, or at the centre of the ship if the
  // file does not say where that is. It ends at the ship it hits.
  updateBeams(time, camera, metresPerPixel) {
    const object = new THREE.Object3D();
    let count = 0;
    for (const shot of this.recording.shots[nearestFrame(this.recording.times, time)]) {
      const centre = this.locate(shot.by, time);
      if (!centre) continue;
      const start = shot.from
        ? this.mount(shot.by, centre, shot.from, camera, metresPerPixel) : centre;
      const end = this.locate(shot.hit, time) ?? new THREE.Vector3(...shot.end);
      const nearest = new THREE.Line3(start, end)
        .closestPointToPoint(camera.position, true, new THREE.Vector3());
      const width = Math.max(
        BEAM_RADIUS,
        (MIN_BEAM_PIXELS / 2) * metresPerPixel * nearest.distanceTo(camera.position),
      );
      object.position.copy(start);
      object.lookAt(end);
      object.scale.set(width, width, Math.max(start.distanceTo(end), 1e-3));
      object.updateMatrix();
      this.beams.setMatrixAt(count, object.matrix);
      this.beams.setColorAt(count, this.colours.get(this.boids.get(shot.by).team));
      count++;
    }
    this.beams.count = count;
  }

  updateFireballs(time, camera, metresPerPixel) {
    const matrix = new THREE.Matrix4();
    const colour = new THREE.Color();
    let count = 0;
    for (const { time: start, position, size, pixels } of this.explosions) {
      const age = (time - start) / EXPLOSION_TIME;
      if (age < 0 || age >= 1) continue;
      const centre = new THREE.Vector3(...position);
      const full = Math.max(
        3 * size,
        (pixels / 2) * metresPerPixel * centre.distanceTo(camera.position),
      );
      matrix.makeScale(1, 1, 1)
        .scale(new THREE.Vector3().setScalar(full * Math.sqrt(age + 0.05)))
        .setPosition(centre);
      // From white through orange to nothing
      const left = 1 - age;
      colour.setRGB(left, 0.75 * left ** 2, 0.5 * left ** 4);
      this.fireballs.setMatrixAt(count, matrix);
      this.fireballs.setColorAt(count, colour);
      count++;
    }
    this.fireballs.count = count;
  }

  // ECM is a sphere that grows to its full reach and fades.
  updatePulses(time) {
    const matrix = new THREE.Matrix4();
    const colour = new THREE.Color();
    let count = 0;
    for (const { time: start, position, radius } of this.pulses) {
      const age = (time - start) / PULSE_TIME;
      if (age < 0 || age >= 1) continue;
      const size = Math.max(radius * age, 1e-3);
      matrix.makeScale(size, size, size).setPosition(...position);
      this.rings.setMatrixAt(count, matrix);
      this.rings.setColorAt(count, colour.setRGB(0.3 * (1 - age), 0.7 * (1 - age), 1 - age));
      count++;
    }
    this.rings.count = count;
  }

  dispose() {
    for (const mesh of this.meshes) mesh.dispose();
  }
}
