import * as THREE from 'three';
import { ball, box, material, mesh, plate, radialMap, seeded, texture } from './mesh.mjs';

const random = seeded(193);
const contactMap = radialMap('21,13,9');

function contact(parent, x, y, z, width, depth) {
  const patch = plate(parent, width, depth, contactMap, x, y + 0.005, z, {
    opacity: 0.68, depthWrite: false,
  });
  patch.rotation.x = -Math.PI / 2;
}

export function bread(parent, x, y, z, rotation) {
  const loaf = new THREE.Group();
  parent.add(loaf);
  loaf.position.set(x, y + 0.21, z);
  loaf.rotation.y = rotation;
  contact(parent, x, y, z, 1.08, 0.71);

  const geometry = new THREE.SphereGeometry(1, 64, 40);
  const positions = geometry.attributes.position;
  const colors = [];
  const golden = new THREE.Color('#d79243');
  const crust = new THREE.Color('#94502a');
  const score = new THREE.Color('#fbd59a');
  const color = new THREE.Color();
  for (let index = 0; index < positions.count; index++) {
    const u = positions.getX(index);
    const v = positions.getY(index);
    const w = positions.getZ(index);
    const seam = Math.min(...[-0.43, 0, 0.43].map(offset => Math.abs(u - offset - 0.26 * w)));
    const opening = v > 0.33 && seam < 0.07 ? 1 - seam / 0.07 : 0;
    const grain = 0.005 * Math.sin(u * 49 + w * 33) * Math.cos(v * 48 - w * 62);
    positions.setXYZ(index, (u + u * grain) * 0.48,
      Math.max(-0.2, v * (0.32 - u * 0.025) + grain - opening * 0.061), w * 0.31);
    color.copy(crust).lerp(golden, Math.max(0, v));
    color.lerp(score, opening * 0.89).multiplyScalar(0.88 + 0.18 * random());
    colors.push(color.r, color.g, color.b);
  }
  geometry.setAttribute('color', new THREE.Float32BufferAttribute(colors, 3));
  geometry.computeVertexNormals();
  mesh(loaf, geometry, material('#ffffff', 0.88, { vertexColors: true }));
}

function cheeseCrust(seed) {
  const cheeseRandom = seeded(seed);
  return texture((context, w, h) => {
    context.fillStyle = '#fff3d4';
    context.fillRect(0, 0, w, h);
    for (let index = 0; index < 85; index++) {
      const x = cheeseRandom() * w;
      const y = cheeseRandom() * h;
      const radius = 4 + cheeseRandom() * 18;
      const toast = context.createRadialGradient(x, y, 0, x, y, radius);
      toast.addColorStop(0, index % 4 === 0 ? '#ab591aab' : '#d59a50a3');
      toast.addColorStop(0.55, '#e3b46c70');
      toast.addColorStop(1, '#eec48a00');
      context.fillStyle = toast;
      context.fillRect(x - radius, y - radius, radius * 2, radius * 2);
    }
    for (let index = 0; index < 130; index++) {
      const x = cheeseRandom() * w;
      const y = cheeseRandom() * h;
      context.fillStyle = index % 3 === 0 ? '#9a582b7a' : '#fff8e4a0';
      context.beginPath();
      context.ellipse(x, y, 1 + cheeseRandom() * 3, 1 + cheeseRandom() * 2, 0.3, 0, Math.PI * 2);
      context.fill();
    }
    for (let stripe = 0; stripe < 3; stripe++) {
      const center = 59 + 61 * stripe + cheeseRandom() * 20;
      for (let blot = 0; blot < 13; blot++) {
        const y = 31 + blot * 11;
        const x = center + 0.26 * (y - h / 2) + cheeseRandom() * 6;
        context.fillStyle = blot % 4 === 0 ? '#934a23' : '#b56c30ac';
        context.beginPath();
        context.ellipse(x, y, 2 + cheeseRandom() * 5, 3 + cheeseRandom() * 8, -0.29, 0, Math.PI * 2);
        context.fill();
      }
    }
  }, 256, 200);
}

function cheeseGeometry(seed) {
  const irregularity = seeded(seed);
  const corners = [
    [-0.29, -0.11], [-0.24, -0.18], [-0.08, -0.20], [0.09, -0.19],
    [0.26, -0.17], [0.29, -0.09], [0.28, 0.074], [0.23, 0.173],
    [0.05, 0.199], [-0.137, 0.167], [-0.25, 0.176], [-0.28, 0.053],
  ].map(([x, y]) => new THREE.Vector2(x + (irregularity() - 0.5) * 0.036,
    y + (irregularity() - 0.5) * 0.027));
  const outline = new THREE.Shape(corners);
  const geometry = new THREE.ExtrudeGeometry(outline, {
    depth: 0.053 + irregularity() * 0.018, bevelEnabled: true, bevelSize: 0.011,
    bevelThickness: 0.009, bevelSegments: 3, curveSegments: 1,
  });
  const position = geometry.attributes.position;
  const uv = geometry.attributes.uv;
  for (let vertex = 0; vertex < position.count; vertex++) {
    uv.setXY(vertex, (position.getX(vertex) + 0.33) / 0.66,
      (position.getY(vertex) + 0.24) / 0.48);
  }
  return geometry;
}

export function halloumi(parent, x, y, z) {
  const board = material('#946244');
  const cheeseSide = material('#f7e9c4', 0.91, { emissive: '#513c1e', emissiveIntensity: 0.34 });
  contact(parent, x, y, z, 1.14, 0.92);
  box(parent, 0.99, 0.065, 0.86, board, x, y + 0.033, z);
  for (let index = 0; index < 3; index++) {
    const seed = 41 + 216 * index;
    const face = material('#fff7e2', 0.83, { map: cheeseCrust(seed) });
    const slice = mesh(parent, cheeseGeometry(seed), [face, cheeseSide],
      x - 0.15 + index * 0.15, y + 0.08 + index * 0.041, z - 0.162 + index * 0.14);
    slice.rotation.set(-Math.PI / 2 - index * 0.035, 0.027 * index, -0.20 + index * 0.25);
  }
}

function leaf(parent, x, y, z, length, angle, paint) {
  const outline = new THREE.Shape();
  outline.moveTo(0, 0);
  outline.quadraticCurveTo(length * 0.43, -length * 0.3, length, 0);
  outline.quadraticCurveTo(length * 0.41, length * 0.32, 0, 0);
  const geometry = new THREE.ShapeGeometry(outline, 8);
  const points = geometry.attributes.position;
  for (let index = 0; index < points.count; index++) {
    points.setZ(index, 0.12 * Math.sin(points.getX(index) / length * Math.PI));
  }
  geometry.computeVertexNormals();
  const shape = mesh(parent, geometry, paint, x, y, z);
  shape.rotation.set(-1.18, 0.42, angle);
  return shape;
}

export function produce(parent, x, y, z) {
  const tomatoColors = ['#d65138', '#b53827', '#ed7d42', '#dd6248'].map(color => material(color, 0.48));
  const greens = ['#738d40', '#496c38', '#95a954'].map(color => material(color, 0.63, {
    side: THREE.DoubleSide,
  }));
  contact(parent, x, y, z, 1.14, 0.94);
  for (const [index, [dx, dz, size]] of [[-0.29, -0.11, 0.20], [0.2, -0.16, 0.23],
    [0.31, 0.21, 0.18], [-0.08, 0.19, 0.23], [0.02, -0.02, 0.17]].entries()) {
    const fruit = ball(parent, tomatoColors[index % 4], x + dx, y + size * 0.71, z + dz,
      size, size * 0.82, size * (0.91 + 0.15 * random()));
    fruit.rotation.y = random() * Math.PI;
    for (let petal = 0; petal < 5; petal++) {
      leaf(parent, x + dx, y + size * 1.48, z + dz, size * 0.69, petal * 1.25, greens[0]);
    }
  }
  const leaves = [];
  for (let index = 0; index < 9; index++) {
    leaves.push(leaf(parent, x + 0.38 + random() * 0.16, y + 0.03 + index * 0.026,
      z - 0.28 + random() * 0.12, 0.27 + random() * 0.22, index * 0.67, greens[index % 3]));
  }
  return leaves;
}
