import * as THREE from 'three';
import { choice } from './settings.mjs';

const extensions = ['.png', '.jpg', '.jpeg', '.webp', '.svg'];

// A slot for one of the timeline's image assets, named as the timeline's
// assets name it. A beat may leave a slot out: the preview draws it empty
// and the master profile rejects it.
export function image() {
  return {
    required: false,
    slot: true,
    fallback: null,
    check(value, { assets = {} } = {}) {
      if (typeof value !== 'string' || !Object.hasOwn(assets, value)) return 'must name one of the timeline\'s assets';
      const file = assets[value].toLowerCase();
      return extensions.some(extension => file.endsWith(extension)) ? null : 'must name a PNG, JPEG, WebP or SVG image';
    },
  };
}

// How an image fills a box of another shape: cover crops it, contain shows all of it.
export const fit = () => choice(['cover', 'contain'], 'cover');

async function load(kit, asset) {
  const source = new Image();
  source.src = kit.assets[asset];
  try {
    await source.decode();
  } catch {
    throw new Error(`image asset "${asset}" cannot be decoded`);
  }
  if (!source.naturalWidth || !source.naturalHeight) throw new Error(`image asset "${asset}" has no size of its own`);
  return source;
}

// A box that holds an image asset, fitted by cover or contain and clipped to
// rounded corners. The radius is one length or four, clockwise from the top
// left. Without an asset the box is drawn as an empty slot. Sizes are in
// frame units and the plane's origin is the top left of the box.
export async function createImage(kit, { asset, fit = 'cover', width, height, radius = 0 }) {
  const canvas = document.createElement('canvas');
  canvas.width = Math.ceil(width * kit.density);
  canvas.height = Math.ceil(height * kit.density);
  const context = canvas.getContext('2d');
  context.scale(kit.density, kit.density);
  context.beginPath();
  context.roundRect(0, 0, width, height, radius);
  context.clip();
  context.imageSmoothingQuality = 'high';

  const texture = new THREE.CanvasTexture(canvas);
  texture.colorSpace = THREE.SRGBColorSpace;
  texture.generateMipmaps = false;
  texture.minFilter = THREE.LinearFilter;
  const plane = { width: canvas.width / kit.density, height: canvas.height / kit.density };
  const geometry = new THREE.PlaneGeometry(plane.width, plane.height).translate(plane.width / 2, -plane.height / 2, 0);
  const object = new THREE.Mesh(geometry, new THREE.MeshBasicMaterial({ map: texture, transparent: true }));

  // Draw a picture into the box. This is the one place the box's content is
  // set: a still shows its image once, and content that changes from frame
  // to frame shows each frame's picture here before the frame is drawn.
  function show(source) {
    const sourceWidth = source.naturalWidth ?? source.width;
    const sourceHeight = source.naturalHeight ?? source.height;
    const scale = (fit === 'cover' ? Math.max : Math.min)(width / sourceWidth, height / sourceHeight);
    context.fillStyle = kit.colours.surface;
    context.fillRect(0, 0, width, height);
    context.drawImage(
      source,
      (width - sourceWidth * scale) / 2, (height - sourceHeight * scale) / 2,
      sourceWidth * scale, sourceHeight * scale,
    );
    texture.needsUpdate = true;
  }

  // An empty slot: a dashed outline with a cross through it, so a template
  // reads as waiting for its image.
  function showEmpty() {
    const line = kit.spacing / 8;
    context.fillStyle = kit.colours.surface;
    context.fillRect(0, 0, width, height);
    context.strokeStyle = kit.colours.mutedText;
    context.lineWidth = line;
    context.setLineDash([line * 4, line * 4]);
    const inset = kit.spacing;
    // Where a diagonal meets the rounded corner of the outline.
    const corner = inset + kit.cornerRadius * (1 - Math.SQRT1_2);
    context.beginPath();
    context.roundRect(inset, inset, width - 2 * inset, height - 2 * inset, kit.cornerRadius);
    context.moveTo(corner, corner);
    context.lineTo(width - corner, height - corner);
    context.moveTo(width - corner, corner);
    context.lineTo(corner, height - corner);
    context.stroke();
    texture.needsUpdate = true;
  }

  if (asset) show(await load(kit, asset));
  else showEmpty();
  return { object, width, height, show };
}
