import * as THREE from 'three';

let scratch;

function wrap(context, copy, width) {
  const lines = [];
  for (const paragraph of copy.split('\n')) {
    let line = '';
    for (const word of paragraph.split(/\s+/).filter(Boolean)) {
      const next = line ? `${line} ${word}` : word;
      if (line && context.measureText(next).width > width) {
        lines.push(line);
        line = word;
      } else {
        line = next;
      }
    }
    lines.push(line);
  }
  return lines;
}

// Copy wrapped to a box and drawn from the brand kit's fonts. Sizes are in
// frame units. The plane's origin is the top left of the box, and its height
// runs from the first line's ascent to the last line's descent.
export function createText(kit, { copy, size, colour, width, weight = 400, align = 'left', lineHeight = 1.2, tracking = 0 }) {
  const font = kit.font(weight, size);
  const style = context => {
    context.font = font;
    context.letterSpacing = `${tracking * size}px`;
  };
  scratch ??= document.createElement('canvas').getContext('2d');
  style(scratch);
  const lines = wrap(scratch, copy, width);
  const { fontBoundingBoxAscent: ascent, fontBoundingBoxDescent: descent } = scratch.measureText('');
  const leading = lineHeight * size;
  const height = (lines.length - 1) * leading + ascent + descent;

  const canvas = document.createElement('canvas');
  canvas.width = Math.ceil(width * kit.density);
  canvas.height = Math.ceil(height * kit.density);
  const context = canvas.getContext('2d');
  context.scale(kit.density, kit.density);
  style(context);
  context.fillStyle = colour;
  context.textAlign = align;
  const x = align === 'center' ? width / 2 : 0;
  lines.forEach((line, index) => context.fillText(line, x, ascent + index * leading));

  const texture = new THREE.CanvasTexture(canvas);
  texture.colorSpace = THREE.SRGBColorSpace;
  texture.generateMipmaps = false;
  texture.minFilter = THREE.LinearFilter;
  const plane = { width: canvas.width / kit.density, height: canvas.height / kit.density };
  const geometry = new THREE.PlaneGeometry(plane.width, plane.height).translate(plane.width / 2, -plane.height / 2, 0);
  const object = new THREE.Mesh(geometry, new THREE.MeshBasicMaterial({ map: texture, transparent: true }));
  return { object, width, height, lines };
}
