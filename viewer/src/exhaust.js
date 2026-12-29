import * as THREE from 'three';

const IDLE = 0.15; // brightness of an engine that is not thrusting
const FULL_THRUST = 2.5; // m/s^2, for full brightness

// Glowing engine exhausts for every ship. Each one is a soft ellipsoid around
// a nozzle, which gets longer and brighter with thrust.
export class Exhausts {
  // Nozzles are { position, radius: [x, y] }, in units of the ship's width.
  constructor(nozzles, shipCount) {
    this.nozzles = nozzles;
    const count = nozzles.length * shipCount;
    const geometry = new THREE.SphereGeometry(1, 16, 12);
    this.glow = new THREE.InstancedBufferAttribute(
      new Float32Array(Math.max(count, 1)), 1,
    );
    this.glow.setUsage(THREE.DynamicDrawUsage);
    geometry.setAttribute('glow', this.glow);
    this.mesh = new THREE.InstancedMesh(geometry, createMaterial(), Math.max(count, 1));
    this.mesh.count = count;
    this.mesh.frustumCulled = false;
    this.matrix = new THREE.Matrix4();
    this.local = new THREE.Matrix4();
  }

  // Place the exhausts of one ship, given its matrix and forward thrust, and
  // the condition of its parts if it is damaged. Broken drives do not glow.
  set(ship, shipMatrix, thrust, conditions) {
    // Most thrust is gentle, and the square root keeps it visible
    const power = Math.sqrt(Math.min(thrust / FULL_THRUST, 1));
    this.nozzles.forEach(({ position, radius, part }, i) => {
      const index = ship * this.nozzles.length + i;
      const size = conditions?.[part] === 0 ? 0 : 1;
      this.local
        .makeScale(size * radius[0], size * radius[1], size * radius[0] * (1 + 5 * power))
        .setPosition(...position);
      this.mesh.setMatrixAt(index, this.matrix.multiplyMatrices(shipMatrix, this.local));
      this.glow.setX(index, IDLE + (1 - IDLE) * power);
    });
  }

  update() {
    this.mesh.instanceMatrix.needsUpdate = true;
    this.glow.needsUpdate = true;
  }
}

// Brightness depends on how much of the ellipsoid the line of sight passes
// through, so the edges are soft from every direction.
function createMaterial() {
  return new THREE.ShaderMaterial({
    transparent: true,
    depthWrite: false,
    blending: THREE.AdditiveBlending,
    vertexShader: /* glsl */ `
      #include <common>
      #include <logdepthbuf_pars_vertex>
      attribute float glow;
      varying float vGlow;
      varying vec3 vPoint;
      varying vec3 vEye;
      void main() {
        mat4 toView = modelViewMatrix * instanceMatrix;
        vGlow = glow;
        vPoint = position;
        vEye = (inverse(toView) * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
        gl_Position = projectionMatrix * toView * vec4(position, 1.0);
        #include <logdepthbuf_vertex>
      }`,
    fragmentShader: /* glsl */ `
      #include <common>
      #include <logdepthbuf_pars_fragment>
      varying float vGlow;
      varying vec3 vPoint;
      varying vec3 vEye;
      void main() {
        #include <logdepthbuf_fragment>
        float depth = abs(dot(normalize(vPoint), normalize(vPoint - vEye)));
        float light = depth * depth * vGlow;
        vec3 colour = mix(vec3(0.1, 0.35, 1.0), vec3(1.0), light * light);
        gl_FragColor = vec4(colour * light * 1.5, 1.0);
        #include <colorspace_fragment>
      }`,
  });
}
