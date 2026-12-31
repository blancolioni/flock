import * as THREE from 'three';
import { OrbitControls } from 'three/addons/controls/OrbitControls.js';
import { Bands } from './bands.js';
import { wreckAt } from './breakup.js';
import { Pods } from './pods.js';
import { COCKPIT_FOV, LOOKS } from './cockpit.js';
import { Exhausts } from './exhaust.js';
import { findEyes } from './eyes.js';
import { Fight } from './fight.js';
import { pickBoid } from './pick.js';
import { frameAt, sampleTrack } from './recording.js';
import { createShip, enlargement, FREE_SIZE, packConditions } from './ships.js';
import { Wrecks } from './wrecks.js';

const FOV = 50; // degrees
const CLICK_MOVE = 4; // a pointer that moves further than this turns the view, in pixels

// Draws one recording, and owns the playback clock and the camera.
export class FlockScene {
  constructor(container, recording, onTime, onEnd, onChoose) {
    this.container = container;
    this.recording = recording;
    this.onTime = onTime;
    this.onEnd = onEnd;
    this.onChoose = onChoose; // called with the index of a ship that is clicked
    this.time = recording.times[0];
    this.endTime = recording.times[recording.times.length - 1];
    this.playing = false;
    this.speed = 1;
    this.attached = null;
    this.look = null; // one of LOOKS in the cockpit, or null outside the ship
    this.chaseLengths = 4; // distance behind a boid, in lengths of that boid
    this.state = {
      position: [0, 0, 0], velocity: [0, 0, 0],
      forward: [0, 0, 1], up: [0, 1, 0], thrust: 0, alarm: 0,
    };
    this.right = new THREE.Vector3();
    this.up = new THREE.Vector3();
    this.forward = new THREE.Vector3();

    this.renderer = new THREE.WebGLRenderer({
      antialias: true,
      logarithmicDepthBuffer: true, // scenes range from metres to 100s of km
    });
    this.renderer.setPixelRatio(window.devicePixelRatio);
    container.appendChild(this.renderer.domElement);

    this.scene = new THREE.Scene();
    this.scene.background = new THREE.Color('#0b0e14');
    this.scene.add(new THREE.HemisphereLight('#ffffff', '#445066', 1.6));
    const sun = new THREE.DirectionalLight('#ffffff', 2);
    sun.position.set(1, 1, 1);
    this.scene.add(sun);

    this.camera = new THREE.PerspectiveCamera(FOV, 1, 0.1, 1e7);
    this.controls = new OrbitControls(this.camera, this.renderer.domElement);

    this.box = new THREE.Box3(
      new THREE.Vector3(...recording.bounds.min),
      new THREE.Vector3(...recording.bounds.max),
    );
    this.scene.add(new THREE.Box3Helper(this.box, new THREE.Color('#2a3242')));
    this.addBoids();
    this.addObstacles();
    this.addGoals();
    this.blastTimes = new Map(recording.blasts.map((blast) => [blast.missile, blast.time]));
    this.fight = new Fight(recording);
    this.bands = new Bands(recording.boids);
    this.pods = new Pods(recording);
    this.wrecks = new Wrecks(recording);
    this.scene.add(...this.wrecks.meshes, ...this.fight.meshes, ...this.bands.meshes, ...this.pods.meshes);

    this.onWheel = (event) => {
      if (this.attached === null || this.look) return;
      event.preventDefault();
      this.chaseLengths = THREE.MathUtils.clamp(
        this.chaseLengths * Math.exp(event.deltaY * 0.001),
        1.5,
        5e5,
      );
    };
    this.renderer.domElement.addEventListener('wheel', this.onWheel, {
      passive: false,
    });
    this.addPointer();

    this.resize();
    this.resizeObserver = new ResizeObserver(() => this.resize());
    this.resizeObserver.observe(container);
    this.resetView();
    this.lastTick = performance.now();
    this.renderer.setAnimationLoop(() => this.tick());
  }

  // Choose ships by clicking on them. Dragging is left to the controls of the camera.
  addPointer() {
    const canvas = this.renderer.domElement;
    let pressed = null;
    this.pointerListeners = {
      pointerdown: (event) => {
        pressed = event.isPrimary && event.button === 0 ? [event.clientX, event.clientY] : null;
      },
      pointermove: (event) => {
        if (event.buttons !== 0) return;
        canvas.style.cursor = this.pick(event) === null ? '' : 'pointer';
      },
      pointerup: (event) => {
        if (!pressed || !event.isPrimary) return;
        const moved = Math.hypot(event.clientX - pressed[0], event.clientY - pressed[1]);
        pressed = null;
        if (moved > CLICK_MOVE) return;
        const index = this.pick(event);
        if (index !== null) this.onChoose(index);
      },
      pointercancel: () => { pressed = null; },
    };
    for (const [type, listener] of Object.entries(this.pointerListeners)) {
      canvas.addEventListener(type, listener);
    }
  }

  // The index of the ship under the pointer, or null.
  pick(event) {
    const { left, top, width, height } = this.renderer.domElement.getBoundingClientRect();
    const { boids, obstacles } = this.recording;
    const boid = pickBoid({
      x: event.clientX - left, y: event.clientY - top, width, height,
      camera: this.camera,
      fleets: this.fleets.filter((fleet) => fleet.ship !== 'missile'),
      rocks: this.obstacleGroups.flatMap((group, index) => (
        group.visible ? [{ position: group.position, radius: obstacles[index].radius }] : []
      )),
    });
    return boid && boids.indexOf(boid);
  }

  addBoids() {
    this.sizes = new Map(); // of each boid along its longest side, in metres
    this.eyes = new Map(); // of each pilot for each of LOOKS, as [ahead, above, beside] in metres
    const missiles = this.recording.missiles.map((m) => ({ ...m, ship: 'missile', radius: 0.42 }));
    // One fleet for each kind of ship in each team
    const kinds = new Map(
      [...this.recording.boids, ...missiles].map(
        ({ team, ship }) => [`${team} ${ship}`, { team, ship }],
      ),
    );
    this.fleets = [...kinds.values()].map(({ team, ship }) => {
      const boids = [...this.recording.boids, ...missiles].filter(
        (boid) => boid.team === team && boid.ship === ship,
      );
      const { geometry, reach, materials, nozzles, highlight, partCount } = createShip(
        team, ship ?? this.recording.ships.get(team), this.recording.designs,
      );
      const given = this.recording.eyes.get(ship ?? this.recording.ships.get(team));
      const found = given ? {} : findEyes(geometry);
      for (const boid of boids) {
        const size = boid.radius ? boid.radius / reach : FREE_SIZE;
        this.sizes.set(boid, size);
        this.eyes.set(boid, Object.fromEntries(Object.keys(LOOKS).map(
          (look) => [look, given ?? found[look].map((value) => size * value)],
        )));
      }
      const alarm = new THREE.InstancedBufferAttribute(new Float32Array(boids.length), 1);
      alarm.setUsage(THREE.DynamicDrawUsage);
      geometry.setAttribute('alarm', alarm);
      // The condition of the parts of ships that are made from them
      const conditions = partCount ? [0, 1, 2, 3, 4, 5].map((i) => {
        const four = new THREE.InstancedBufferAttribute(
          new Float32Array(4 * boids.length).fill(packConditions()), 4,
        );
        four.setUsage(THREE.DynamicDrawUsage);
        geometry.setAttribute(`conditions${i}`, four);
        return four;
      }) : [];
      const mesh = new THREE.InstancedMesh(geometry, materials, boids.length);
      mesh.frustumCulled = false;
      const exhausts = new Exhausts(nozzles, boids.length);
      this.scene.add(mesh, exhausts.mesh);
      return { team, ship, boids, mesh, exhausts, highlight, alarm, conditions, partCount };
    });
  }

  addObstacles() {
    this.obstacleGroups = this.recording.obstacles.map((obstacle) => {
      const group = new THREE.Group();
      group.add(
        new THREE.Mesh(
          new THREE.SphereGeometry(obstacle.radius, 64, 32),
          new THREE.MeshStandardMaterial({
            color: obstacle.atmosphere ? '#4f7a5b' : '#7d7468',
            roughness: 1,
          }),
        ),
      );
      if (obstacle.atmosphere) {
        group.add(
          new THREE.Mesh(
            new THREE.SphereGeometry(
              obstacle.radius + obstacle.atmosphere.height, 64, 32,
            ),
            new THREE.MeshBasicMaterial({
              color: '#6db3ff',
              transparent: true,
              opacity: 0.12,
              depthWrite: false,
              side: THREE.DoubleSide,
            }),
          ),
        );
      }
      this.scene.add(group);
      return group;
    });
  }

  // One wire sphere per team, shown where the team is heading.
  addGoals() {
    this.goalMeshes = new Map(
      this.recording.teams.map((team) => {
        const mesh = new THREE.Mesh(
          new THREE.SphereGeometry(1, 16, 8),
          new THREE.MeshBasicMaterial({
            wireframe: true,
            transparent: true,
            opacity: 0.25,
            depthWrite: false,
          }),
        );
        mesh.visible = false;
        this.scene.add(mesh);
        return [team, mesh];
      }),
    );
  }

  setTeamColours(colours) {
    for (const { team, highlight } of this.fleets) highlight.set(colours[team]);
    this.fight.setTeamColours(colours);
    for (const [team, mesh] of this.goalMeshes) {
      mesh.material.color.set(colours[team]);
    }
  }

  setTime(time) {
    this.time = time;
    this.onTime(time);
  }

  setPlaying(playing) {
    if (playing && this.time >= this.endTime) {
      this.setTime(this.recording.times[0]);
    }
    this.playing = playing;
  }

  // Attach to a boid by its index, or return to the overview with null.
  attach(index) {
    const wasAttached = this.attached !== null;
    this.attached = index;
    this.controls.enabled = index === null;
    if (index === null && wasAttached) this.resetView();
  }

  // Look out of the cockpit of the boid that the camera is attached to, or at it from behind
  // with null.
  setLook(look) {
    this.look = look;
    this.camera.fov = look ? COCKPIT_FOV : FOV;
    this.camera.updateProjectionMatrix();
  }

  // Look in from the maximum z side, far enough back to see the whole box.
  resetView() {
    const centre = this.box.getCenter(new THREE.Vector3());
    const size = this.box.getSize(new THREE.Vector3());
    const slope = Math.tan(THREE.MathUtils.degToRad(this.camera.fov / 2));
    const distance = Math.max(
      size.y / 2 / slope,
      size.x / 2 / (slope * this.camera.aspect),
      5 * Math.max(FREE_SIZE, ...this.sizes.values()),
    );
    this.camera.up.set(0, 1, 0);
    this.camera.position.set(
      centre.x, centre.y, this.box.max.z + 1.05 * distance,
    );
    this.controls.target.copy(centre);
    this.controls.update();
  }

  resize() {
    const { clientWidth: width, clientHeight: height } = this.container;
    if (width === 0 || height === 0) return;
    this.renderer.setSize(width, height);
    this.camera.aspect = width / height;
    this.camera.updateProjectionMatrix();
  }

  tick() {
    const now = performance.now();
    const elapsed = Math.min((now - this.lastTick) / 1000, 0.1);
    this.lastTick = now;
    if (this.playing) {
      const time = Math.min(this.time + elapsed * this.speed, this.endTime);
      this.setTime(time);
      if (time >= this.endTime) {
        this.playing = false;
        this.onEnd();
      }
    }
    this.updateCamera();
    this.updateObstacles();
    this.updateGoals();
    this.updateBoids();
    this.fight.update(this.time, this.camera, this.metresPerPixel());
    this.wrecks.update(this.time, this.camera, this.metresPerPixel());
    const frame = frameAt(this.recording.times, this.time);
    for (const extra of [this.bands, this.pods]) {
      extra.update(this.time, frame, (boid) => this.place(boid));
    }
    this.renderer.render(this.scene, this.camera);
  }

  updateCamera() {
    if (this.attached === null) {
      this.controls.update();
      return;
    }
    const { times, boids } = this.recording;
    sampleTrack(boids[this.attached], times, this.time, this.state);
    const wreck = wreckAt(this.recording, boids[this.attached], this.time);
    const position = new THREE.Vector3(...(wreck ?? this.state).position);
    const distance = this.chaseLengths * this.sizes.get(boids[this.attached]);
    this.findAxes();
    if (this.look) {
      this.camera.position.copy(position).add(this.onAxes(this.eyes.get(boids[this.attached])[this.look]));
      this.camera.up.copy(this.up);
      this.camera.lookAt(
        this.onAxes(LOOKS[this.look].towards).add(this.camera.position),
      );
      return;
    }
    this.camera.position
      .copy(position)
      .addScaledVector(this.forward, -distance)
      .addScaledVector(this.up, 0.3 * distance);
    this.camera.up.copy(this.up);
    this.camera.lookAt(
      position.addScaledVector(this.forward, distance),
    );
  }

  // A place on the ship whose axes findAxes has found, as an offset in the world. There,
  // this.right is on the left.
  onAxes([ahead, above, beside]) {
    return new THREE.Vector3()
      .addScaledVector(this.forward, ahead)
      .addScaledVector(this.up, above)
      .addScaledVector(this.right, -beside);
  }

  // Where a boid is now, its axes, and how much larger to draw it, or null if it does not exist.
  place(boid) {
    if (!sampleTrack(boid, this.recording.times, this.time, this.state)) return null;
    this.findAxes();
    const position = new THREE.Vector3(...this.state.position);
    return {
      position,
      enlarge: enlargement(boid, position.distanceTo(this.camera.position), this.metresPerPixel()),
      left: this.right, up: this.up, forward: this.forward,
    };
  }

  // Work out which way the boid in this.state points.
  findAxes() {
    this.up.fromArray(this.state.up);
    this.forward.fromArray(this.state.forward).normalize();
    this.right.crossVectors(this.up, this.forward);
    if (this.right.lengthSq() < 1e-6) {
      // Not moving, or turning on the spot
      this.forward.set(this.up.y, this.up.z, this.up.x);
      this.right.crossVectors(this.up, this.forward);
    }
    this.right.normalize();
    this.forward.normalize();
    this.up.crossVectors(this.forward, this.right);
  }

  updateObstacles() {
    const { times, obstacles } = this.recording;
    obstacles.forEach((obstacle, index) => {
      const group = this.obstacleGroups[index];
      group.visible = sampleTrack(obstacle, times, this.time, this.state);
      group.position.fromArray(this.state.position);
    });
  }

  updateGoals() {
    const { times, goals } = this.recording;
    for (const mesh of this.goalMeshes.values()) mesh.visible = false;
    for (const goal of goals[frameAt(times, this.time)]) {
      const mesh = this.goalMeshes.get(goal.team);
      if (!mesh) continue; // a team with a route but no boids
      mesh.visible = true;
      mesh.position.fromArray(goal.position);
      mesh.scale.setScalar(goal.radius);
    }
  }

  // At a distance of one metre from the camera.
  metresPerPixel() {
    const slope = Math.tan(THREE.MathUtils.degToRad(this.camera.fov / 2));
    return (2 * slope) / this.container.clientHeight;
  }

  updateBoids() {
    const { times } = this.recording;
    const frame = frameAt(times, this.time);
    const metresPerPixel = this.metresPerPixel();
    const matrix = new THREE.Matrix4();
    const position = new THREE.Vector3();
    const scale = new THREE.Vector3();
    for (const { boids, mesh, exhausts, alarm, conditions, partCount } of this.fleets) {
      boids.forEach((boid, index) => {
        const present = sampleTrack(boid, times, this.time, this.state)
          && !(boid.ship === 'missile' && this.time >= this.blastTimes.get(boid.id));
        position.fromArray(this.state.position);
        this.findAxes();
        const distance = position.distanceTo(this.camera.position);
        const enlarge = enlargement(boid, distance, metresPerPixel);
        scale.setScalar(present ? this.sizes.get(boid) * enlarge : 0);
        matrix
          .makeBasis(this.right, this.up, this.forward)
          .scale(scale)
          .setPosition(position);
        mesh.setMatrixAt(index, matrix);
        const parts = boid.parts?.[frame];
        for (let i = 0; i < (partCount ?? 0); i += 2) {
          conditions[i >> 3].setComponent(
            index, (i >> 1) % 4, packConditions(parts?.[i], parts?.[i + 1]),
          );
        }
        exhausts.set(index, matrix, this.state.thrust, parts);
        const dead = this.time >= times[boid.deadFrom ?? times.length];
        alarm.setX(index, dead ? -1 : this.state.alarm);
      });
      mesh.instanceMatrix.needsUpdate = true;
      alarm.needsUpdate = true;
      for (const four of conditions) four.needsUpdate = true;
      exhausts.update();
    }
  }

  dispose() {
    this.renderer.setAnimationLoop(null);
    this.resizeObserver.disconnect();
    this.controls.dispose();
    this.renderer.domElement.removeEventListener('wheel', this.onWheel);
    for (const [type, listener] of Object.entries(this.pointerListeners)) {
      this.renderer.domElement.removeEventListener(type, listener);
    }
    this.scene.traverse((object) => {
      object.geometry?.dispose();
      for (const material of [object.material ?? []].flat()) {
        material.map?.dispose();
        material.dispose();
      }
    });
    for (const { mesh, exhausts } of this.fleets) {
      mesh.dispose();
      exhausts.mesh.dispose();
    }
    this.fight.dispose();
    this.bands.dispose();
    this.pods.dispose();
    this.wrecks.dispose();
    this.renderer.dispose();
    this.renderer.domElement.remove();
  }
}
