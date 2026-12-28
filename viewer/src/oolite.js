// Reads Oolite's .dat model format, as far as its textured models with
// per-vertex normals need. Does not depend on React or three.js.

// Returns unindexed triangles, with one group per material. Oolite's axes are
// left-handed (x right, y up, z forward), so x is negated for three.js.
export function parseOoliteModel(text) {
  const lines = text
    .split(/\r?\n/)
    .map((line) => line.replace(/\/\/.*/, '').trim())
    .filter(Boolean);
  const count = (key) => {
    const line = lines.find((l) => l.startsWith(`${key} `));
    if (!line) throw new Error(`The model has no ${key}.`);
    return Number(line.split(/\s+/)[1]);
  };
  const section = (name, length) => {
    const start = lines.findIndex((l) => l.split(/\s+/)[0] === name) + 1;
    if (start === 0) throw new Error(`The model has no ${name}.`);
    return lines.slice(start, start + length);
  };
  const numbers = (line) => line.split(/[\s,]+/).map(Number);

  const vertexCount = count('NVERTS');
  const faceCount = count('NFACES');
  const vertices = section('VERTEX', vertexCount).map(numbers);
  const vertexNormals = section('NORMALS', vertexCount).map(numbers);
  const names = section('NAMES', count('NAMES'));
  // Face: colour (3), normal (3), number of corners, corners
  const corners = section('FACES', faceCount).map((l) => numbers(l).slice(7));
  // Texture: material, scale (2), then u and v for each corner
  const textures = section('TEXTURES', faceCount).map(numbers);

  const positions = [];
  const normals = [];
  const uvs = [];
  const groups = names.map((name, material) => {
    const start = positions.length / 3;
    corners.forEach((face, index) => {
      if (textures[index][0] !== material) return;
      face.forEach((vertex, corner) => {
        const [x, y, z] = vertices[vertex];
        const [nx, ny, nz] = vertexNormals[vertex];
        positions.push(-x, y, z);
        normals.push(-nx, ny, nz);
        uvs.push(...textures[index].slice(3 + 2 * corner, 5 + 2 * corner));
      });
    });
    return { name, start, count: positions.length / 3 - start };
  });
  return { positions, normals, uvs, groups };
}
