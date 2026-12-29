import * as THREE from 'three';

const BAND_COLOUR = new THREE.Color('#8fa4c8');
const WALL_COLOUR = new THREE.Color('#58c7ff');

// The sizes here are for a ship of length one that faces +z, with x to the left. The
// bands are further apart in front than behind.
export const LENGTH = 1.25;
export const WIDTH = 0.95;
export const FRONT_HEIGHT = 0.34;
export const BACK_HEIGHT = 0.2;
export const WALL_PLACE = 0.36 * WIDTH; // from the middle

// Four corners, each with a place on the surface from 0 to 1 both ways.
function sheet(corners) {
  const geometry = new THREE.BufferGeometry();
  geometry.setAttribute('position', new THREE.Float32BufferAttribute(corners.flat(), 3));
  geometry.setAttribute('uv', new THREE.Float32BufferAttribute([0, 0, 1, 0, 1, 1, 0, 1], 2));
  geometry.setIndex([0, 1, 2, 0, 2, 3]);
  return geometry;
}

const band = (side) => sheet([
  [-WIDTH / 2, side * BACK_HEIGHT, -LENGTH / 2], [WIDTH / 2, side * BACK_HEIGHT, -LENGTH / 2],
  [WIDTH / 2, side * FRONT_HEIGHT, LENGTH / 2], [-WIDTH / 2, side * FRONT_HEIGHT, LENGTH / 2],
]);

const wall = (side) => {
  const x = side * WALL_PLACE;
  return sheet([
    [x, -BACK_HEIGHT, -LENGTH / 2], [x, BACK_HEIGHT, -LENGTH / 2],
    [x, FRONT_HEIGHT, LENGTH / 2], [x, -FRONT_HEIGHT, LENGTH / 2],
  ]);
};

// Faint ripples that fade away towards the edges of the sheet.
const material = () => new THREE.ShaderMaterial({
  transparent: true,
  depthWrite: false,
  side: THREE.DoubleSide,
  blending: THREE.AdditiveBlending,
  uniforms: { time: { value: 0 } },
  vertexShader: /* glsl */ `
    #include <common>
    #include <logdepthbuf_pars_vertex>
    varying vec3 vColour;
    varying vec2 vPlace;
    void main() {
      vColour = instanceColor;
      vPlace = uv;
      gl_Position = projectionMatrix * modelViewMatrix * instanceMatrix * vec4(position, 1.0);
      #include <logdepthbuf_vertex>
    }`,
  fragmentShader: /* glsl */ `
    #include <common>
    #include <logdepthbuf_pars_fragment>
    uniform float time;
    varying vec3 vColour;
    varying vec2 vPlace;
    void main() {
      #include <logdepthbuf_fragment>
      vec2 inside = min(vPlace, 1.0 - vPlace);
      float middle = smoothstep(0.0, 0.3, inside.x) * smoothstep(0.0, 0.3, inside.y);
      float ripple = 0.5 + 0.5 * sin(30.0 * vPlace.y - 3.0 * time + 3.0 * sin(6.0 * vPlace.x));
      gl_FragColor = vec4(vColour * middle * (0.006 + 0.014 * ripple * ripple), 1.0);
      #include <colorspace_fragment>
    }`,
});

// The bands above and below ships that have them, and the walls on their sides. Walls
// get fainter as they get weaker. Everything is gone when the ship's drive is.
export class Bands {
  constructor(boids) {
    this.boids = boids.filter((boid) => boid.walls);
    const count = Math.max(1, this.boids.length);
    this.material = material();
    this.sheets = [
      { geometry: band(1) }, { geometry: band(-1) },
      { geometry: wall(1), side: 0 }, { geometry: wall(-1), side: 1 }, // left is +x
    ].map(({ geometry, side }) => {
      const mesh = new THREE.InstancedMesh(geometry, this.material, count);
      mesh.setColorAt(0, new THREE.Color()); // makes room for the colours
      mesh.frustumCulled = false;
      mesh.count = this.boids.length;
      return { mesh, side };
    });
    this.meshes = this.sheets.map(({ mesh }) => mesh);
    this.matrix = new THREE.Matrix4();
    this.colour = new THREE.Color();
  }

  // `place` gives the position and axes of a boid now, and how much larger than it is to
  // draw it, or null if it is not there.
  update(time, frame, place) {
    this.material.uniforms.time.value = time;
    this.boids.forEach((boid, index) => {
      const at = place(boid);
      const left = boid.walls[2 * frame];
      const exists = at && !Number.isNaN(left);
      const length = exists ? 2 * boid.radius * at.enlarge : 0;
      if (exists) this.matrix.makeBasis(at.left, at.up, at.forward);
      else this.matrix.identity();
      this.matrix.scale(new THREE.Vector3().setScalar(length));
      if (exists) this.matrix.setPosition(at.position);
      for (const { mesh, side } of this.sheets) {
        mesh.setMatrixAt(index, this.matrix);
        this.colour.copy(side === undefined ? BAND_COLOUR : WALL_COLOUR);
        if (side !== undefined) this.colour.multiplyScalar(boid.walls[2 * frame + side] || 0);
        mesh.setColorAt(index, this.colour);
      }
    });
    for (const mesh of this.meshes) {
      mesh.instanceMatrix.needsUpdate = true;
      mesh.instanceColor.needsUpdate = true;
    }
  }

  dispose() {
    for (const mesh of this.meshes) {
      mesh.geometry.dispose();
      mesh.dispose();
    }
    this.material.dispose();
  }
}
