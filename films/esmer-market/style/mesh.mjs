import * as THREE from 'three';

export const brand = { pine: '#173e30', paper: '#faf6eb', rust: '#a13c28' };

export const material = (color, roughness = 0.75, extra = {}) => (
  new THREE.MeshStandardMaterial({ color, roughness, ...extra })
);

export function mesh(parent, geometry, paint, x = 0, y = 0, z = 0) {
  const shape = new THREE.Mesh(geometry, paint);
  shape.position.set(x, y, z);
  parent.add(shape);
  return shape;
}

export function box(parent, width, height, depth, paint, x, y, z) {
  return mesh(parent, new THREE.BoxGeometry(width, height, depth), paint, x, y, z);
}

export function ball(parent, paint, x, y, z, width, height, depth) {
  const shape = mesh(parent, new THREE.SphereGeometry(1, 24, 16), paint, x, y, z);
  shape.scale.set(width, height, depth);
  return shape;
}

export function panel(parent, width, height, corner, depth, paint, x, y, z) {
  const outline = new THREE.Shape();
  const a = width / 2;
  const b = height / 2;
  outline.moveTo(-a + corner, -b);
  outline.lineTo(a - corner, -b);
  outline.quadraticCurveTo(a, -b, a, -b + corner);
  outline.lineTo(a, b - corner);
  outline.quadraticCurveTo(a, b, a - corner, b);
  outline.lineTo(-a + corner, b);
  outline.quadraticCurveTo(-a, b, -a, b - corner);
  outline.lineTo(-a, -b + corner);
  outline.quadraticCurveTo(-a, -b, -a + corner, -b);
  const geometry = new THREE.ExtrudeGeometry(outline, {
    depth, bevelEnabled: false, curveSegments: 10,
  });
  return mesh(parent, geometry, paint, x, y, z);
}

export function texture(draw, width, height) {
  const canvas = document.createElement('canvas');
  canvas.width = width;
  canvas.height = height;
  draw(canvas.getContext('2d'), width, height);
  const map = new THREE.CanvasTexture(canvas);
  map.colorSpace = THREE.SRGBColorSpace;
  map.anisotropy = 4;
  return map;
}

export function plate(parent, width, height, map, x, y, z, options = {}) {
  const paint = new THREE.MeshBasicMaterial({ map, transparent: true, ...options });
  return mesh(parent, new THREE.PlaneGeometry(width, height), paint, x, y, z);
}

export function seeded(seed) {
  return () => {
    seed = (Math.imul(seed, 1664525) + 1013904223) >>> 0;
    return seed / 0x100000000;
  };
}

export function radialMap(rgb) {
  return texture((context, w, h) => {
    const shadow = context.createRadialGradient(w / 2, h / 2, 0, w / 2, h / 2, w / 2);
    shadow.addColorStop(0, `rgba(${rgb},1)`);
    shadow.addColorStop(0.35, `rgba(${rgb},0.58)`);
    shadow.addColorStop(1, `rgba(${rgb},0)`);
    context.fillStyle = shadow;
    context.fillRect(0, 0, w, h);
  }, 128, 128);
}
