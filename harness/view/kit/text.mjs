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

const codePoint = character => `U+${character.codePointAt(0).toString(16).toUpperCase().padStart(4, '0')}`;

// The sizes to try: the size asked for, then a unit less at a time, then the
// minimum itself.
function* sizes(size, minSize) {
  for (let next = size; next > minSize; next -= 1) yield next;
  yield Math.min(size, minSize);
}

// Copy fitted to a box and drawn from the brand kit's fonts. Sizes are in
// frame units. Copy wraps to the box's width. While a word is wider than the
// box, or the lines are more or taller than the box holds, the size comes
// down a unit at a time to minSize. Copy that does not fit there is an error,
// and so is a character that the brand kit's fonts have no glyph for. The
// error names the copy with name. The plane's origin is the top left of the
// box, and its height runs from the first line's ascent to the last line's
// descent. The result carries the size the copy was drawn at.
export function createText(kit, {
  copy, size, minSize = size, colour, width, height = Infinity, maxLines = Infinity,
  weight = 400, align = 'left', lineHeight = 1.2, tracking = 0, name = 'copy',
}) {
  const style = (context, size) => {
    context.font = kit.font(weight, size);
    context.letterSpacing = `${tracking * size}px`;
  };
  // A letter typed with a combining mark is drawn as the one letter it spells.
  copy = copy.normalize('NFC');
  const drawn = copy.split(/\s+/).filter(Boolean).join(' ');
  const missing = [...drawn].find(character => !kit.hasGlyph(weight, character));
  if (missing) {
    throw new Error(`${name} "${copy}" uses "${missing}" (${codePoint(missing)}), which has no glyph in the brand kit's fonts`);
  }
  scratch ??= document.createElement('canvas').getContext('2d');

  let fitted;
  for (const candidate of sizes(size, minSize)) {
    style(scratch, candidate);
    const lines = wrap(scratch, copy, width);
    const { fontBoundingBoxAscent: ascent, fontBoundingBoxDescent: descent } = scratch.measureText('');
    const leading = lineHeight * candidate;
    const block = (lines.length - 1) * leading + ascent + descent;
    if (lines.length <= maxLines && block <= height && lines.every(line => scratch.measureText(line).width <= width)) {
      fitted = { size: candidate, lines, ascent, leading, height: block };
      break;
    }
  }
  if (!fitted) {
    throw new Error(`${name} "${copy}" is too long for its place. It does not fit at the minimum size of ${Math.min(size, minSize)}`);
  }
  const { lines, ascent, leading } = fitted;

  const canvas = document.createElement('canvas');
  canvas.width = Math.ceil(width * kit.density);
  canvas.height = Math.ceil(fitted.height * kit.density);
  const context = canvas.getContext('2d');
  context.scale(kit.density, kit.density);
  style(context, fitted.size);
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
  return { object, width, height: fitted.height, lines, size: fitted.size };
}
