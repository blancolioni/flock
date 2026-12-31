import * as THREE from 'three';
import { blastOnBand, onShip, partPosition, shotOnBand } from './band-hits.js';
import { findBolts, findExplosions, isLarge, sampleTrack } from './recording.js';
import { enlargement } from './ships.js';

const BOLT_LENGTH = 9; // metres
const BOLT_RADIUS = 0.15;
const MIN_BOLT_PIXELS = 4; // width of distant bolts
const FLASH_TIME = 0.2; // seconds that a hit lights up
const FLASH_SIZE = 0.7; // metres
const FLASH_COLOUR = new THREE.Color('#ff9a2e');
const MIN_FLASH_PIXELS = 16;
const SHIELD_TIME = 0.4; // seconds that a shield lights up after a hit
const SHIELD_SIZE = 1.15; // compared with the ship
const LOCAL_SHIELD_SIZE = 5; // metres around a hit on a large ship
const SHIELD_COLOUR = new THREE.Color('#6fb7ff');
const RIPPLE_SIZE = 5; // metres around a shot that a band or wall stops
const BLAST_RIPPLE_TIME = 0.9; // seconds, for a missile
const BLAST_RIPPLE_SIZE = 11; // metres
const LANCE_TIME = 0.8; // seconds that a lance and its hit on a wall can be seen
const LANCE_RADIUS = 0.45; // metres
const MIN_LANCE_PIXELS = 10;
const LANCE_RIPPLE_SIZE = 16; // metres
const LANCE_COLOUR = new THREE.Color('#b98cff');
const LINGER_TIME = Math.max(SHIELD_TIME, LANCE_TIME); // after a shot arrives
const WHITE = new THREE.Color('#ffffff');
const CORE = new THREE.Color(0.25, 0.25, 0.25); // added to the colour of the team
const EXPLOSION_TIME = 1.5; // seconds
const MIN_EXPLOSION_PIXELS = 30;
const BLAST_SIZES = { explosion: 2, puff: 0.4, pod: 3.5 }; // compared with a ship that explodes
const EXPLODIUM_SIZE = 0.7; // the same, for each metre that it reaches: its fireball is twice as wide
const EXPLODIUM_PIXELS = 100; // from far away, for each metre: 13 for the fuel tank of a small ship
const PULSE_TIME = 1; // seconds that ECM takes to spread

const boltMaterial = () =>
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

// A bubble, brightest around the point that faces +z and along its edge.
const shieldMaterial = () =>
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
      varying float vFacing;
      void main() {
        vec4 place = modelViewMatrix * instanceMatrix * vec4(position, 1.0);
        vColour = instanceColor;
        vNormal = mat3(modelViewMatrix) * mat3(instanceMatrix) * normal;
        vToEye = -place.xyz;
        vFacing = position.z;
        gl_Position = projectionMatrix * place;
        #include <logdepthbuf_vertex>
      }`,
    fragmentShader: /* glsl */ `
      #include <common>
      #include <logdepthbuf_pars_fragment>
      varying vec3 vColour;
      varying vec3 vNormal;
      varying vec3 vToEye;
      varying float vFacing;
      void main() {
        #include <logdepthbuf_fragment>
        float edge = 1.0 - abs(dot(normalize(vNormal), normalize(vToEye)));
        float near = smoothstep(-0.2, 1.0, vFacing);
        gl_FragColor = vec4(vColour * (0.7 * near * near + (0.15 + near) * edge * edge), 1.0);
        #include <colorspace_fragment>
      }`,
  });

// A ring on a flat sheet, around a bright spot in the middle.
const rippleMaterial = () =>
  new THREE.ShaderMaterial({
    transparent: true,
    depthWrite: false,
    side: THREE.DoubleSide,
    blending: THREE.AdditiveBlending,
    vertexShader: /* glsl */ `
      #include <common>
      #include <logdepthbuf_pars_vertex>
      varying vec3 vColour;
      varying vec2 vPlace;
      void main() {
        vColour = instanceColor;
        vPlace = position.xy;
        gl_Position = projectionMatrix * modelViewMatrix * instanceMatrix * vec4(position, 1.0);
        #include <logdepthbuf_vertex>
      }`,
    fragmentShader: /* glsl */ `
      #include <common>
      #include <logdepthbuf_pars_fragment>
      varying vec3 vColour;
      varying vec2 vPlace;
      void main() {
        #include <logdepthbuf_fragment>
        float far = length(vPlace);
        float ring = smoothstep(0.45, 0.8, far) * (1.0 - smoothstep(0.8, 1.0, far));
        float spot = pow(max(1.0 - far, 0.0), 2.0);
        gl_FragColor = vec4(vColour * (0.6 * ring + spot), 1.0);
        #include <colorspace_fragment>
      }`,
  });

// Laser bolts and explosions. Those that a band or wall stops are drawn there. Does nothing for a recording without a battle.
export class Fight {
  constructor(recording) {
    this.recording = recording;
    this.boids = new Map(recording.boids.map((boid) => [boid.id, boid]));
    this.explosions = findExplosions(recording).map((e) => ({ ...e, pixels: MIN_EXPLOSION_PIXELS }));
    for (const blast of recording.blasts) {
      const { kind, time, position, radius } = blast;
      const size = kind === 'explodium' ? EXPLODIUM_SIZE * radius : BLAST_SIZES[kind];
      if (!size) continue;
      const stopper = this.boids.get(blast.stopped_by);
      const sheet = stopper && blastOnBand(stopper, recording.times, blast);
      const band = sheet && { boid: stopper, ...sheet };
      this.explosions.push({
        time, position, size, band,
        part: kind === 'explodium' ? blast.part : null, // these stay with the ship
        ship: this.boids.get(blast.ship),
        pixels: kind === 'explodium' ? EXPLODIUM_PIXELS * radius : MIN_EXPLOSION_PIXELS * size / 2,
      });
    }
    this.pulses = recording.blasts.filter((blast) => blast.kind === 'ecm');

    this.bolts = findBolts(recording);
    this.longest = Math.max(0, ...this.bolts.map((bolt) => bolt.arrives - bolt.fired));
    // Those that arrive within any time as long as a flight and a flash together
    let most = 1;
    for (let first = 0, last = 0; last < this.bolts.length; last++) {
      const since = this.bolts[last].arrives - this.longest - LINGER_TIME;
      while (this.bolts[first].arrives < since) first++;
      most = Math.max(most, last - first + 1);
    }
    const bolt = new THREE.CylinderGeometry(1, 1, 1, 8, 1);
    bolt.translate(0, 0.5, 0).rotateX(Math.PI / 2); // from the origin to +z
    this.streaks = this.instances(bolt, boltMaterial(), 2 * most); // a glow and a core
    this.flashes = this.instances(new THREE.SphereGeometry(1, 16, 10), fireMaterial(), most);
    this.shields = this.instances(new THREE.SphereGeometry(1, 28, 18), shieldMaterial(), most);
    this.fireballs = this.instances(
      new THREE.SphereGeometry(1, 20, 14), fireMaterial(),
      Math.max(1, this.explosions.length),
    );
    this.ripples = this.instances(
      new THREE.CircleGeometry(1, 40), rippleMaterial(), most + recording.blasts.filter((blast) => blast.stopped_by).length,
    );
    this.rings = this.instances(
      new THREE.SphereGeometry(1, 32, 16),
      new THREE.MeshBasicMaterial({
        transparent: true, opacity: 0.15, wireframe: true, depthWrite: false,
        blending: THREE.AdditiveBlending,
      }),
      Math.max(1, this.pulses.length),
    );
    this.meshes = [this.streaks, this.flashes, this.shields, this.fireballs, this.ripples, this.rings];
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
        Number(team), new THREE.Color(colour).lerp(WHITE, 0.05),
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

  // Where a bolt hits a large ship, which moves on while the bolt flies. The end of the
  // bolt is where that was when it was fired. Null if the ship is gone.
  hitPoint(bolt, time) {
    const before = this.locate(bolt.hit, bolt.fired);
    const now = this.locate(bolt.hit, time);
    return before && now
      ? new THREE.Vector3(...bolt.end).add(now).sub(before) : null;
  }

  // Where a weapon is on a ship at `centre`, which locate has just found. `from` is
  // [forward, up, right] from the centre of the ship, as in the file.
  mount(id, centre, [ahead, above, beside], camera, metresPerPixel) {
    const scale = enlargement(
      this.boids.get(id), centre.distanceTo(camera.position), metresPerPixel,
    );
    return centre.clone().addScaledVector(this.turn([ahead, above, beside]), scale);
  }

  // A direction on the ship that locate has just found, as one in the world.
  turn([ahead, above, beside]) {
    const forward = new THREE.Vector3(...this.state.forward).normalize();
    const right = forward.clone().cross(new THREE.Vector3(...this.state.up)).normalize();
    const up = right.clone().cross(forward);
    return forward.multiplyScalar(ahead).addScaledVector(up, above).addScaledVector(right, beside);
  }

  // Where a bolt that was stopped meets the bands or walls of its target, as a place on
  // that ship and the way that the sheet faces. Null if it does not have them.
  bandHit(bolt) {
    if (bolt.band === undefined) {
      const boid = bolt.shielded ? this.boids.get(bolt.hit) : undefined;
      const start = boid?.walls && this.locate(bolt.by, bolt.fired);
      const { times } = this.recording;
      const from = start && onShip(boid, times, bolt.fired, start.toArray());
      bolt.band = from
        ? shotOnBand(boid.radius, from, onShip(boid, times, bolt.fired, bolt.end)) : null;
    }
    return bolt.band;
  }

  // Draws a ring that spreads over a band or wall, and returns its centre, or null if the
  // ship is gone. `age` goes from 0 to 1.
  ripple(boid, { place, normal }, time, age, size, camera, metresPerPixel) {
    const centre = this.locate(boid.id, time);
    if (!centre) return null;
    const object = new THREE.Object3D();
    object.position.copy(this.mount(boid.id, centre, place, camera, metresPerPixel));
    object.lookAt(object.position.clone().add(this.turn(normal)));
    object.scale.setScalar(size * (0.3 + 0.7 * Math.sqrt(age))
      * enlargement(boid, centre.distanceTo(camera.position), metresPerPixel));
    object.updateMatrix();
    this.ripples.setMatrixAt(this.ripples.count, object.matrix);
    this.ripples.setColorAt(
      this.ripples.count++, SHIELD_COLOUR.clone().multiplyScalar(0.8 * (1 - age)),
    );
    return object.position;
  }

  update(time, camera, metresPerPixel) {
    this.ripples.count = 0;
    this.updateBolts(time, camera, metresPerPixel);
    this.updateFireballs(time, camera, metresPerPixel);
    this.updatePulses(time);
    for (const mesh of this.meshes) {
      mesh.instanceMatrix.needsUpdate = true;
      mesh.instanceColor.needsUpdate = true;
    }
  }

  // A bolt flies in a straight line from the weapon that fired it, or from the centre of
  // the ship if the file does not say where that is, to the ship it hits.
  updateBolts(time, camera, metresPerPixel) {
    const object = new THREE.Object3D();
    const colour = new THREE.Color();
    let pieces = 0;
    let flashes = 0;
    let shields = 0;
    for (let i = this.firstBolt(time - LINGER_TIME); i < this.bolts.length; i++) {
      const bolt = this.bolts[i];
      if (bolt.arrives > time + this.longest) break;
      if (bolt.fired > time) continue;
      if (bolt.lance) {
        pieces = this.updateLance(bolt, time, camera, metresPerPixel, pieces);
        continue;
      }
      const landed = time >= bolt.arrives;
      const lights = bolt.shielded ? SHIELD_TIME : FLASH_TIME;
      if (landed && (bolt.hit === undefined || time >= bolt.arrives + lights)) continue;
      const centre = this.locate(bolt.by, bolt.fired);
      if (!centre) continue;
      const start = bolt.from
        ? this.mount(bolt.by, centre, bolt.from, camera, metresPerPixel) : centre;
      const teamColour = this.colours.get(this.boids.get(bolt.by).team);

      const band = this.bandHit(bolt);
      if (landed && band) {
        this.ripple(
          this.boids.get(bolt.hit), band, time, (time - bolt.arrives) / SHIELD_TIME,
          RIPPLE_SIZE, camera, metresPerPixel,
        );
        continue;
      }
      if (landed) {
        // On the side of the hull that the bolt came from, and moving with the ship
        const large = isLarge(this.boids.get(bolt.hit));
        const target = large ? this.hitPoint(bolt, time) : this.locate(bolt.hit, time);
        if (target && bolt.shielded) {
          const boid = this.boids.get(bolt.hit);
          const left = 1 - (time - bolt.arrives) / SHIELD_TIME;
          object.position.copy(target);
          object.lookAt(start);
          object.scale.setScalar((large ? LOCAL_SHIELD_SIZE : SHIELD_SIZE * (boid.radius ?? 1))
            * enlargement(boid, target.distanceTo(camera.position), metresPerPixel));
          object.updateMatrix();
          this.shields.setMatrixAt(shields, object.matrix);
          this.shields.setColorAt(shields++, colour.copy(SHIELD_COLOUR).multiplyScalar(0.65 * left));
          continue;
        }
        const place = target ?? new THREE.Vector3(...bolt.end);
        const distance = place.distanceTo(camera.position);
        if (target && !large) {
          const boid = this.boids.get(bolt.hit);
          place.addScaledVector(
            start.clone().sub(target).normalize(),
            0.5 * (boid.radius ?? 1) * enlargement(boid, distance, metresPerPixel),
          );
        }
        const left = 1 - (time - bolt.arrives) / FLASH_TIME;
        const size = Math.max(FLASH_SIZE, (MIN_FLASH_PIXELS / 2) * metresPerPixel * distance);
        object.position.copy(place);
        object.scale.setScalar(size * (1.3 - 0.6 * left));
        object.updateMatrix();
        this.flashes.setMatrixAt(flashes, object.matrix);
        this.flashes.setColorAt(
          flashes++, colour.copy(FLASH_COLOUR).multiplyScalar(1.4 * left),
        );
        continue;
      }

      const target = band && this.locate(bolt.hit, bolt.arrives);
      const end = target ? this.mount(bolt.hit, target, band.place, camera, metresPerPixel) : (this.boids.has(bolt.hit) && isLarge(this.boids.get(bolt.hit))
        ? this.hitPoint(bolt, bolt.arrives) : this.locate(bolt.hit, bolt.arrives)) ?? new THREE.Vector3(...bolt.end);
      const length = Math.max(start.distanceTo(end), 1e-3);
      const ahead = length * (time - bolt.fired) / (bolt.arrives - bolt.fired);
      const course = end.clone().sub(start).divideScalar(length);
      const tip = start.clone().addScaledVector(course, ahead);
      const width = Math.max(
        BOLT_RADIUS,
        (MIN_BOLT_PIXELS / 2) * metresPerPixel * tip.distanceTo(camera.position),
      );
      // Distant bolts are longer too, or they would look like dots
      const behind = Math.max(ahead - Math.max(BOLT_LENGTH, 5 * width), 0);
      object.position.copy(start).addScaledVector(course, behind);
      object.lookAt(end);
      for (const core of [false, true]) {
        const across = core ? 0.3 * width : width;
        object.scale.set(across, across, Math.max(ahead - behind, 1e-3));
        object.updateMatrix();
        this.streaks.setMatrixAt(pieces, object.matrix);
        this.streaks.setColorAt(pieces++, core ? CORE : teamColour);
      }
    }
    this.streaks.count = pieces;
    this.flashes.count = flashes;
    this.shields.count = shields;
  }

  // A lance is a beam that stays on for a moment and moves with both ships. Returns how
  // many streaks there are then.
  updateLance(bolt, time, camera, metresPerPixel, pieces) {
    const age = (time - bolt.arrives) / LANCE_TIME;
    if (age < 0 || age >= 1) return pieces;
    const band = this.bandHit(bolt);
    const target = band && this.ripple(
      this.boids.get(bolt.hit), band, time, age, LANCE_RIPPLE_SIZE, camera, metresPerPixel,
    );
    const end = target ?? this.hitPoint(bolt, time) ?? new THREE.Vector3(...bolt.end);
    const centre = this.locate(bolt.by, time);
    if (!centre) return pieces;
    const start = bolt.from
      ? this.mount(bolt.by, centre, bolt.from, camera, metresPerPixel) : centre;
    const nearest = new THREE.Line3(start, end)
      .closestPointToPoint(camera.position, true, new THREE.Vector3());
    const width = Math.max(
      LANCE_RADIUS,
      (MIN_LANCE_PIXELS / 2) * metresPerPixel * nearest.distanceTo(camera.position),
    );
    const object = new THREE.Object3D();
    object.position.copy(start);
    object.lookAt(end);
    const left = (1 - age) ** 2;
    for (const core of [false, true]) {
      const across = width * (core ? 0.35 : 1);
      object.scale.set(across, across, Math.max(start.distanceTo(end), 1e-3));
      object.updateMatrix();
      this.streaks.setMatrixAt(pieces, object.matrix);
      this.streaks.setColorAt(
        pieces++, (core ? WHITE : LANCE_COLOUR).clone().multiplyScalar(left),
      );
    }
    return pieces;
  }

  // The first bolt that arrives at or after this time.
  firstBolt(time) {
    let low = 0;
    let high = this.bolts.length;
    while (low < high) {
      const middle = (low + high) >> 1;
      if (this.bolts[middle].arrives < time) low = middle + 1;
      else high = middle;
    }
    return low;
  }

  updateFireballs(time, camera, metresPerPixel) {
    const matrix = new THREE.Matrix4();
    const colour = new THREE.Color();
    let count = 0;
    for (const { time: start, position, size, pixels, band, ship, part } of this.explosions) {
      const age = (time - start) / EXPLOSION_TIME;
      if (age < 0 || age >= 1) continue;
      const at = part && ship ? partPosition(this.recording, ship, part, time) : position;
      if (!at) continue; // the ship is gone, with an explosion of its own
      const spread = (time - start) / BLAST_RIPPLE_TIME;
      const centre = (band && this.ripple(
        band.boid, band, time, Math.min(spread, 1), BLAST_RIPPLE_SIZE, camera, metresPerPixel,
      )) ?? new THREE.Vector3(...at);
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
