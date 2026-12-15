import * as THREE from 'three';
import { ball, box, material, mesh, panel, plate, radialMap, seeded, texture } from './mesh.mjs';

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

const halloumiMap = texture((context, w, h) => {
  const cheeseRandom = seeded(661);
  context.fillStyle = '#f1dab0';
  context.fillRect(0, 0, w, h);
  for (let index = 0; index < 1400; index++) {
    context.fillStyle = index % 4 === 0 ? '#94684030' : '#fff4da70';
    context.beginPath();
    context.ellipse(cheeseRandom() * w, cheeseRandom() * h, cheeseRandom() * 2.8,
      cheeseRandom() * 2.1, 0, 0, Math.PI * 2);
    context.fill();
  }
  for (let index = 0; index < 4; index++) {
    context.fillStyle = '#783616bf';
    context.beginPath();
    context.ellipse(76 + index * 36, h / 2, 6, 67, -0.22, 0, Math.PI * 2);
    context.fill();
  }
}, 256, 200);

export function halloumi(parent, x, y, z) {
  const board = material('#8d563a');
  const dish = material('#e5c597');
  const cheese = material('#fcf0d7', 0.88);
  contact(parent, x, y, z, 1.3, 0.95);
  box(parent, 1.10, 0.075, 0.87, board, x, y + 0.04, z);
  box(parent, 0.86, 0.011, 0.71, material('#dfb495'), x + 0.02, y + 0.08, z + 0.025);
  for (let index = 0; index < 3; index++) {
    const slice = panel(parent, 0.54, 0.40, 0.072, 0.085, [cheese, dish],
      x - 0.20 + index * 0.18, y + 0.10 + index * 0.053, z - 0.12 + index * 0.14);
    slice.rotation.set(-Math.PI / 2 - index * 0.09, 0.035 * index, -0.12 + index * 0.24);
    const marks = plate(slice, 0.46, 0.32, halloumiMap, 0, 0, 0.087,
      { opacity: 0.79, depthWrite: true });
    marks.material.color.set('#fff5df');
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
  for (let index = 0; index < 9; index++) {
    leaf(parent, x + 0.38 + random() * 0.16, y + 0.03 + index * 0.026,
      z - 0.28 + random() * 0.12, 0.27 + random() * 0.22, index * 0.67, greens[index % 3]);
  }
}
