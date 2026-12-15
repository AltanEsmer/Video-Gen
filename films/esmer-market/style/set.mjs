import * as THREE from 'three';
import { bread, halloumi, produce } from './groceries.mjs';
import { ball, box, brand, material, mesh, panel, plate, radialMap, seeded, texture } from './mesh.mjs';

export const directions = {
  lantern: {
    wall: '#514638', structure: '#a58a69', recess: '#345648', trim: '#bc9863',
    counter: '#334936', floor: '#6f624e', sky: '#0a181a', mist: '#20343a',
    warm: '#ffcb82', fill: '#7fa7ab', face: '#173e30', line: '#dcb181',
    foreground: '#482a20', tiles: false,
  },
  enamel: {
    wall: '#57676b', structure: '#a13c28', recess: '#234b4a', trim: '#cfb38e',
    counter: '#234c49', floor: '#4d6066', sky: '#101929', mist: '#283e56',
    warm: '#ffbf8d', fill: '#88b4ef', face: '#173e30', line: '#b8d5ca',
    foreground: '#1b383b', tiles: true,
  },
};

function patternedSurface(color, tiled, flooring = false) {
  const localRandom = seeded(3302);
  const map = texture((context, width, height) => {
    context.fillStyle = color;
    context.fillRect(0, 0, width, height);
    for (let index = 0; index < 14000; index++) {
      const value = localRandom() > 0.53 ? '255,252,239' : '5,12,16';
      context.fillStyle = `rgba(${value},${localRandom() * 0.095})`;
      context.fillRect(localRandom() * width, localRandom() * height, 1 + localRandom() * 3, 1 + localRandom() * 3);
    }
    const repeats = flooring ? 4 : 8;
    if (tiled || flooring) {
      for (let row = 0; row < repeats; row++) {
        for (let column = 0; column < repeats; column++) {
          const value = localRandom() > 0.5 ? '234,224,202' : '10,18,23';
          context.fillStyle = `rgba(${value},${0.04 + localRandom() * 0.095})`;
          const step = width / repeats;
          context.fillRect(column * step + 1, row * step + 1, step - 2, step - 2);
          context.strokeStyle = '#0b131963';
          context.lineWidth = flooring ? 1.5 : 2;
          context.strokeRect(column * step, row * step, step, step);
        }
      }
    }
  }, 512, 512);
  return material('#ffffff', 0.77, { map });
}

function arch(parent, inner, outer, spring, depth, paint, z) {
  const curve = new THREE.Shape();
  curve.moveTo(outer, 0);
  curve.lineTo(outer, spring);
  curve.absarc(0, spring, outer, 0, Math.PI, false);
  curve.lineTo(-outer, 0);
  curve.lineTo(-inner, 0);
  curve.lineTo(-inner, spring);
  curve.absarc(0, spring, inner, Math.PI, 0, true);
  curve.lineTo(inner, 0);
  curve.closePath();
  const geometry = new THREE.ExtrudeGeometry(curve, {
    depth, bevelEnabled: true, bevelSize: 0.012, bevelThickness: 0.013, curveSegments: 45,
  });
  mesh(parent, geometry, paint, 0, 0, z);
}

function facade(scene, style) {
  const wall = patternedSurface(style.wall, style.tiles);
  const frame = material(style.structure, style.tiles ? 0.37 : 0.85);
  const trim = material(style.trim, 0.49, { metalness: 0.26 });
  const pine = material(style.recess, 0.68);
  const rust = material(brand.rust, 0.79);
  if (style.tiles) {
    box(scene, 7.65, 5.12, 0.36, wall, 0, 2.55, -1.02);
    box(scene, 7.8, 0.12, 0.43, pine, 0, 5.14, -0.97);
    box(scene, 7.84, 0.032, 0.45, trim, 0, 5.221, -0.96);
    for (let index = 0; index < 17; index++) {
      const x = (index - 8) * 0.448;
      const fabric = material(index % 2 ? '#cdb095' : brand.rust, 0.94);
      const canvas = box(scene, 0.446, 0.045, 0.91, fabric, x, 4.93, -0.25);
      canvas.rotation.x = 0.22;
      panel(scene, 0.446, 0.27, 0.105, 0.028, fabric, x, 4.72, 0.203);
    }
  } else {
    box(scene, 14, 8, 0.36, wall, 0, 3.8, -1.02);
  }
  box(scene, 14, 0.45, 0.22, pine, 0, 0.225, -0.75);
  box(scene, 4.12, 4.3, 0.18, pine, 0, 2.15, -0.75);
  if (!style.tiles) {
    const niche = material('#183729');
    const shelf = material('#60422f');
    const ceramics = ['#687c56', '#a0653e', '#763f33'].map(color => material(color, 0.66));
    for (const x of [-1.40, 1.40]) {
      panel(scene, 0.78, 1.33, 0.19, 0.06, niche, x, 1.71, -0.642);
      for (const y of [1.26, 1.78]) {
        box(scene, 0.68, 0.045, 0.27, shelf, x, y, -0.52);
        for (let jar = 0; jar < 3; jar++) {
          const jarX = x + (jar - 1) * 0.20;
          const size = 0.073 + jar * 0.008;
          ball(scene, ceramics[jar], jarX, y + 0.11, -0.49, size, 0.12, size);
          mesh(scene, new THREE.CylinderGeometry(size * 0.65, size * 0.65, 0.038, 18),
            trim, jarX, y + 0.222, -0.49);
        }
      }
    }
  }
  arch(scene, 2.02, 2.26, 3.33, 0.14, frame, -0.48);
  arch(scene, 1.98, 2.02, 3.33, 0.04, trim, -0.33);
  for (const x of [-2.64, 2.64]) {
    box(scene, 0.13, 5.85, 0.18, trim, x, 2.65, -0.75);
    box(scene, 0.23, 0.17, 0.27, rust, x, 0.58, -0.70);
  }
  for (const y of [0.74, 2.63, 3.23, 3.89]) {
    box(scene, 4.0, 0.022, 0.025, material('#112d25'), 0, y, -0.65);
  }
  box(scene, 4.1, 0.064, 0.2, trim, 0, 2.56, -0.60);
  const channel = material(style.tiles ? '#5d4c35' : '#1a3b30');
  for (const x of [-1.85, 1.85]) {
    box(scene, 0.08, 2.67, 0.12, channel, x, 1.70, -0.51);
    box(scene, 0.03, 2.63, 0.027, trim, x, 1.70, -0.438);
  }
  if (style.tiles) {
    for (const y of [1.32, 1.41, 1.50]) {
      box(scene, 3.94, 0.021, 0.035, channel, 0, y, -0.636);
    }
  } else {
    for (const x of [-1.59, 1.59]) {
      box(scene, 0.035, 2.26, 0.028, channel, x, 1.42, -0.626);
    }
  }
  if (!style.tiles) box(scene, 4.02, 0.14, 0.25, rust, 0, 4.56, -0.60);
  for (let index = 0; !style.tiles && index < 13; index++) {
    const x = (index - 6) * 0.31;
    const edge = index % 2 === 0;
    box(scene, 0.281, 0.147, 0.027, edge ? frame : rust, x, 4.56, -0.461);
  }
}

function countertop(scene, style) {
  const base = material(style.counter, style.tiles ? 0.48 : 0.78);
  const wood = material(style.tiles ? '#4d625b' : '#654736', 0.79);
  const trim = material(style.trim, 0.48, { metalness: 0.33 });
  const shadow = material(style.foreground, 0.8);
  panel(scene, 3.35, 0.62, 0.12, 0.07, base, 0, 0.49, 2.60);
  box(scene, 3.35, 0.67, 1.5, base, 0, 0.40, 1.85);
  const top = box(scene, 3.57, 0.085, 1.68, wood, 0, 0.79, 1.85);
  box(scene, 3.58, 0.035, 0.035, trim, 0, 0.80, 2.70);
  const cabinetInset = style.tiles ? material('#80664e') : material('#825043');
  if (style.tiles) {
    for (const x of [-1.08, 0, 1.08]) {
      panel(scene, 0.88, 0.43, 0.058, 0.018, cabinetInset, x, 0.50, 2.674);
      panel(scene, 0.827, 0.379, 0.04, 0.019, base, x, 0.50, 2.678);
    }
  } else for (let index = 0; index < 21; index++) {
    box(scene, 0.025, 0.46, 0.013, shadow, (index - 10) * 0.154, 0.52, 2.676);
  }
  for (const x of [-1.47, 1.47]) {
    box(scene, 0.12, 0.17, 0.12, shadow, x, 0.10, 2.55);
  }
  const breadBoard = material(style.tiles ? '#be9670' : '#b57547');
  const breadX = style.tiles ? -1.05 : -0.89;
  box(scene, 1.05, 0.075, 0.99, breadBoard, breadX, 0.87, 2.04);
  bread(scene, breadX, 0.913, 2.13, 0.37);
  halloumi(scene, -0.11, 0.845, 2.32);
  const crate = material(style.tiles ? '#9a5240' : '#986848');
  const crateX = style.tiles ? 1.01 : 0.86;
  box(scene, 1.10, 0.089, 0.91, crate, crateX, 0.90, 2.02);
  for (const x of [crateX - 0.55, crateX + 0.55]) box(scene, 0.056, 0.17, 0.91, crate, x, 0.98, 2.02);
  for (const z of [1.59, 2.45]) box(scene, 1.15, 0.12, 0.057, crate, crateX, 0.96, z);
  const leaves = produce(scene, crateX - 0.04, 0.949, 2.02);

  const distant = material(style.foreground);
  for (const x of [-2.63, 2.63]) {
    box(scene, 0.64, 1.21, 1.5, distant, x, 0.61, 3.6);
    box(scene, 0.69, 0.045, 1.55, trim, x, 1.23, 3.6);
    for (let index = 0; index < 4; index++) {
      ball(scene, material(index % 2 ? '#a9593a' : '#6a683a'), x, 1.37, 3.1 + index * 0.2, 0.18, 0.17, 0.16);
    }
  }
  return { leaves, top, breadBoard, crate };
}

function aisleShelves(scene, style) {
  const frame = material(style.tiles ? '#2f5153' : '#70533d', 0.64);
  const shift = style.tiles ? 0 : -0.38;
  const lip = material(style.trim, 0.68);
  const bin = material('#715744', 0.88);
  const greens = ['#b2aa61', '#708f54', '#8d944d'].map(color => material(color, 0.8));
  for (const z of [-0.53, 0.64]) {
    box(scene, 0.066, 1.70, 0.063, frame, -1.61 + shift, 0.88, z);
    box(scene, 0.066, 1.70, 0.063, frame, -0.90 + shift, 0.88, z);
  }
  for (const [index, y] of [0.34, 0.88, 1.42].entries()) {
    const z = 0.02 - 0.11 * index;
    box(scene, 0.72, 0.075, 1.23 - 0.14 * index, frame, -1.25 + shift, y, z);
    box(scene, 0.73, 0.022, 0.042, lip, -1.25 + shift, y + 0.035, z + 0.62 - index * 0.07);
    for (const [row, dz] of [-0.28, 0.14].entries()) {
      box(scene, 0.63, 0.087, 0.35, bin, -1.25 + shift, y + 0.06, z + dz);
      for (let item = 0; item < 3; item++) {
        ball(scene, greens[(item + index + row) % greens.length], -1.43 + shift + item * 0.18,
          y + 0.14, z + dz, 0.088, 0.071 + item * 0.008, 0.094);
      }
    }
  }
}

function skyBackdrop(scene) {
  const sky = texture((context, w, h) => {
    const night = context.createLinearGradient(0, 0, 0, h);
    night.addColorStop(0, '#0f1b34');
    night.addColorStop(0.50, '#213753');
    night.addColorStop(1, '#344e66');
    context.fillStyle = night;
    context.fillRect(0, 0, w, h);
    const lights = [[0.38, 0.19], [0.63, 0.24], [0.58, 0.17], [0.52, 0.11], [0.45, 0.21]];
    for (const [index, [x, y]] of lights.entries()) {
      context.fillStyle = index === 1 ? '#c8caba' : '#8296b1';
      context.beginPath();
      context.arc(w * x, h * y, index === 1 ? 2 : 1, 0, 2 * Math.PI);
      context.fill();
    }
  }, 960, 680);
  plate(scene, 24, 17, sky, 0, 7.0, -6.0, { fog: false });
}

export function buildSet(scene, style) {
  scene.background = new THREE.Color(style.sky);
  scene.fog = new THREE.Fog(style.mist, 13, 23);
  if (style.tiles) skyBackdrop(scene);
  facade(scene, style);
  const counter = countertop(scene, style);
  aisleShelves(scene, style);
  if (!style.tiles) {
    const shelf = material('#614734', 0.88);
    const edge = material('#957054', 0.78);
    box(scene, 0.79, 0.50, 1.08, shelf, 1.52, 0.25, 3.80);
    box(scene, 0.83, 0.054, 1.14, edge, 1.52, 0.52, 3.80);
    for (const z of [3.33, 3.80, 4.27]) {
      box(scene, 0.023, 0.042, 0.026, shelf, 1.10, 0.53, z);
    }
  }
  const floor = mesh(scene, new THREE.PlaneGeometry(19, 23),
    patternedSurface(style.floor, style.tiles, true), 0, 0, 3);
  floor.rotation.x = -Math.PI / 2;

  const reflected = radialMap(style.tiles ? '217,173,136' : '231,169,96');
  const pavement = plate(scene, 5.7, 6.7, reflected, 0, 0.012, 2.87, {
    opacity: 0.20, depthWrite: false, blending: THREE.AdditiveBlending,
  });
  pavement.rotation.x = -Math.PI / 2;
  const wallWash = plate(scene, 4.0, 2.7, reflected, 0, 2.76, -0.535, {
    opacity: 0.28, depthWrite: false, blending: THREE.AdditiveBlending,
  });
  return { floor, pavement, wallWash, counter };
}
