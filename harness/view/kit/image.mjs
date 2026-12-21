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
    group: 'picture',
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
export async function createImage(kit, { asset, fit = 'cover', width, height, radius = 0, clear = 0 }) {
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
    const drawn = { width: sourceWidth * scale, height: sourceHeight * scale };
    const left = (width - drawn.width) / 2;
    const top = (height - drawn.height) / 2;
    // Contain leaves bands of the slot's surface around the image, so the
    // image itself takes the brand kit's corner radius. Cover fills the slot
    // and takes the slot's corners.
    context.save();
    if (fit === 'contain') {
      context.beginPath();
      context.roundRect(left, top, drawn.width, drawn.height, Math.min(kit.cornerRadius, drawn.width / 2, drawn.height / 2));
      context.clip();
    }
    context.drawImage(source, left, top, drawn.width, drawn.height);
    context.restore();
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
    // A part of the device that lies over the top of the slot, such as a
    // phone's speaker, is `clear` long from the top, and the outline stays
    // below it.
    const top = Math.max(inset, clear + kit.spacing / 2);
    // Where a diagonal meets the rounded corner of the outline.
    const corner = inset + kit.cornerRadius * (1 - Math.SQRT1_2);
    const cornerTop = top + kit.cornerRadius * (1 - Math.SQRT1_2);
    context.beginPath();
    context.roundRect(inset, top, width - 2 * inset, height - inset - top, kit.cornerRadius);
    context.moveTo(corner, cornerTop);
    context.lineTo(width - corner, height - corner);
    context.moveTo(width - corner, cornerTop);
    context.lineTo(corner, height - corner);
    context.stroke();
    texture.needsUpdate = true;
  }

  if (asset) show(await load(kit, asset));
  else showEmpty();
  return { object, width, height, show };
}

// The muted caption that a picture component puts under its picture, and the
// room the picture has: the content box less the caption and one spacing unit.
export function captionRoom(kit, caption) {
  const { content, colours, spacing } = kit;
  const line = caption && kit.text({
    copy: caption, size: 34, colour: colours.mutedText, width: content.width, weight: 600, align: 'center', lineHeight: 1.3,
  });
  return { line, room: { width: content.width, height: content.height - (line ? line.height + spacing : 0) } };
}
