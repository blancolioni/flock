import * as THREE from 'three';
import { OrbitControls } from 'three/addons/controls/OrbitControls.js';
import { frameAt, sampleTrack } from './recording.js';

const BOID_LENGTH = 2; // metres
const MIN_BOID_PIXELS = 10; // distant boids are enlarged to stay visible
const FORWARD = new THREE.Vector3(0, 0, 1);

// Draws one recording, and owns the playback clock and the camera.
export class FlockScene {
  constructor(container, recording, onTime, onEnd) {
    this.container = container;
    this.recording = recording;
    this.onTime = onTime;
    this.onEnd = onEnd;
    this.time = recording.times[0];
    this.endTime = recording.times[recording.times.length - 1];
    this.playing = false;
    this.speed = 1;
    this.attached = null;
    this.chaseDistance = 8 * BOID_LENGTH;
    this.chaseUp = new THREE.Vector3(0, 1, 0);
    this.chaseForward = new THREE.Vector3(0, 0, -1);
    this.state = { position: [0, 0, 0], velocity: [0, 0, 0] };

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

    this.camera = new THREE.PerspectiveCamera(50, 1, 0.1, 1e7);
    this.controls = new OrbitControls(this.camera, this.renderer.domElement);

    this.box = new THREE.Box3(
      new THREE.Vector3(...recording.bounds.min),
      new THREE.Vector3(...recording.bounds.max),
    );
    this.scene.add(new THREE.Box3Helper(this.box, new THREE.Color('#2a3242')));
    this.addBoids();
    this.addObstacles();
    this.addGoals();

    this.onWheel = (event) => {
      if (this.attached === null) return;
      event.preventDefault();
      this.chaseDistance = THREE.MathUtils.clamp(
        this.chaseDistance * Math.exp(event.deltaY * 0.001),
        2 * BOID_LENGTH,
        1e6,
      );
    };
    this.renderer.domElement.addEventListener('wheel', this.onWheel, {
      passive: false,
    });

    this.resize();
    this.resizeObserver = new ResizeObserver(() => this.resize());
    this.resizeObserver.observe(container);
    this.resetView();
    this.lastTick = performance.now();
    this.renderer.setAnimationLoop(() => this.tick());
  }

  addBoids() {
    const geometry = new THREE.ConeGeometry(0.3, 1, 12).rotateX(Math.PI / 2);
    this.boidMesh = new THREE.InstancedMesh(
      geometry,
      new THREE.MeshStandardMaterial({ roughness: 0.6 }),
      Math.max(this.recording.boids.length, 1),
    );
    this.boidMesh.count = this.recording.boids.length;
    this.boidMesh.frustumCulled = false;
    this.scene.add(this.boidMesh);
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
    const colour = new THREE.Color();
    this.recording.boids.forEach((boid, index) => {
      this.boidMesh.setColorAt(index, colour.set(colours[boid.team]));
    });
    for (const [team, mesh] of this.goalMeshes) {
      mesh.material.color.set(colours[team]);
    }
    if (this.boidMesh.instanceColor) this.boidMesh.instanceColor.needsUpdate = true;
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

  // Look in from the maximum z side, far enough back to see the whole box.
  resetView() {
    const centre = this.box.getCenter(new THREE.Vector3());
    const size = this.box.getSize(new THREE.Vector3());
    const slope = Math.tan(THREE.MathUtils.degToRad(this.camera.fov / 2));
    const distance = Math.max(
      size.y / 2 / slope,
      size.x / 2 / (slope * this.camera.aspect),
      5 * BOID_LENGTH,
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
    this.renderer.render(this.scene, this.camera);
  }

  updateCamera() {
    if (this.attached === null) {
      this.controls.update();
      return;
    }
    const { times, boids } = this.recording;
    sampleTrack(boids[this.attached], times, this.time, this.state);
    const position = new THREE.Vector3(...this.state.position);
    const velocity = new THREE.Vector3(...this.state.velocity);
    if (velocity.lengthSq() > 0) this.chaseForward.copy(velocity).normalize();

    // Carry the up direction along, so the view never flips over
    const up = this.chaseUp.addScaledVector(
      this.chaseForward, -this.chaseUp.dot(this.chaseForward),
    );
    if (up.lengthSq() < 1e-6) {
      up.set(1, 0, 0).cross(this.chaseForward);
      if (up.lengthSq() < 1e-6) up.set(0, 0, 1);
    }
    up.normalize();

    this.camera.position
      .copy(position)
      .addScaledVector(this.chaseForward, -this.chaseDistance)
      .addScaledVector(up, 0.3 * this.chaseDistance);
    this.camera.up.copy(up);
    this.camera.lookAt(
      position.addScaledVector(this.chaseForward, this.chaseDistance),
    );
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

  updateBoids() {
    const { times, boids } = this.recording;
    const slope = Math.tan(THREE.MathUtils.degToRad(this.camera.fov / 2));
    const metresPerPixel = (2 * slope) / this.container.clientHeight;
    const matrix = new THREE.Matrix4();
    const position = new THREE.Vector3();
    const velocity = new THREE.Vector3();
    const rotation = new THREE.Quaternion();
    const scale = new THREE.Vector3();
    boids.forEach((boid, index) => {
      const present = sampleTrack(boid, times, this.time, this.state);
      position.fromArray(this.state.position);
      velocity.fromArray(this.state.velocity);
      if (velocity.lengthSq() > 0) {
        rotation.setFromUnitVectors(FORWARD, velocity.normalize());
      } else {
        rotation.identity();
      }
      const distance = position.distanceTo(this.camera.position);
      scale.setScalar(
        present
          ? Math.max(BOID_LENGTH, MIN_BOID_PIXELS * metresPerPixel * distance)
          : 0,
      );
      this.boidMesh.setMatrixAt(index, matrix.compose(position, rotation, scale));
    });
    this.boidMesh.instanceMatrix.needsUpdate = true;
  }

  dispose() {
    this.renderer.setAnimationLoop(null);
    this.resizeObserver.disconnect();
    this.controls.dispose();
    this.renderer.domElement.removeEventListener('wheel', this.onWheel);
    this.scene.traverse((object) => {
      object.geometry?.dispose();
      object.material?.dispose();
    });
    this.boidMesh.dispose();
    this.renderer.dispose();
    this.renderer.domElement.remove();
  }
}
