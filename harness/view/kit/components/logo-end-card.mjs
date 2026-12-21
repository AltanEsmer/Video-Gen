import * as THREE from 'three';
import { fade } from '../fade.mjs';
import { number, text } from '../settings.mjs';

// The shortest time the card must stand still after it has entered.
const readingTime = 1;

export const settings = {
  callToAction: text(),
  supporting: text({ optional: true }),
  logoWidth: number(80, 480, 240),
};

// The brand kit's logo drawn at a width, as sharp as the output allows.
function drawLogo(kit, width) {
  const { naturalWidth, naturalHeight } = kit.logo;
  if (!naturalWidth || !naturalHeight) throw new Error('component logo-end-card cannot size the brand kit logo. Give the logo file a width and a height');
  const canvas = document.createElement('canvas');
  canvas.width = Math.round(width * kit.density);
  canvas.height = Math.round(width * naturalHeight / naturalWidth * kit.density);
  canvas.getContext('2d').drawImage(kit.logo, 0, 0, canvas.width, canvas.height);

  const texture = new THREE.CanvasTexture(canvas);
  texture.colorSpace = THREE.SRGBColorSpace;
  texture.generateMipmaps = false;
  texture.minFilter = THREE.LinearFilter;
  // The plane keeps the logo's own proportions whatever the density, so the
  // layout does not depend on the profile.
  const size = { width, height: width * naturalHeight / naturalWidth };
  const geometry = new THREE.PlaneGeometry(size.width, size.height).translate(size.width / 2, -size.height / 2, 0);
  return { object: new THREE.Mesh(geometry, new THREE.MeshBasicMaterial({ map: texture, transparent: true })), ...size };
}

// The brand kit's logo over an accent rule, a call to action and a
// supporting line, centred in the content box. The logo enters first, then
// the call to action, then the supporting line. After that nothing moves.
export function create(kit, { callToAction, supporting, logoWidth }, beat) {
  const { content, colours, spacing } = kit;
  const entry = kit.motion.duration;
  if (beat.duration < entry + readingTime) {
    throw new Error(`component logo-end-card needs a beat of at least ${entry + readingTime} seconds: ${entry} to enter and ${readingTime} to be read`);
  }

  const snap = length => Math.round(length * kit.density) / kit.density;
  const group = new THREE.Group();
  const rows = [];
  let bottom = 0;

  // Layout is measured in frame units, so the profiles agree on what fits.
  // Positions are rounded to output pixels where they are placed.
  function add(part, order, gap) {
    const y = bottom + gap;
    rows.push({ part, order, x: (content.width - part.width) / 2, y });
    group.add(part.object);
    bottom = y + part.height;
  }

  const copy = { width: content.width, align: 'center' };
  const logo = drawLogo(kit, logoWidth);
  const rule = kit.rect({ width: spacing * 3, height: spacing / 3, radius: spacing / 6, colour: colours.accent });
  const supportingPart = supporting && kit.text({
    ...copy, name: 'supporting', copy: supporting, size: 34, minSize: 26, maxLines: 2,
    colour: colours.mutedText, weight: 400, lineHeight: 1.3,
  });
  // The call to action takes what the other parts leave, down to 40 units.
  const taken = logo.height + spacing * 2 + rule.height + spacing + (supportingPart ? spacing / 2 + supportingPart.height : 0);
  if (taken + 40 * 1.15 > content.height) {
    throw new Error(`component logo-end-card is ${Math.ceil(taken + 40 * 1.15 - content.height)} units taller than the frame allows. Reduce setting "logoWidth"`);
  }
  const callPart = kit.text({
    ...copy, name: 'callToAction', copy: callToAction, size: 56, minSize: 40, maxLines: 3,
    height: content.height - taken, colour: colours.text, weight: 700, lineHeight: 1.15,
  });
  add(logo, 0, 0);
  add(rule, 1, spacing * 2);
  add(callPart, 1, spacing);
  if (supportingPart) add(supportingPart, 2, spacing / 2);
  if (bottom > content.height) {
    throw new Error(`component logo-end-card is ${Math.ceil(bottom - content.height)} units taller than the frame allows. Reduce setting "logoWidth"`);
  }

  const top = snap(content.y + (content.height - bottom) / 2);
  for (const row of rows) {
    row.x = snap(row.x);
    row.y = snap(row.y);
  }
  const rise = spacing * 2;

  function update(context) {
    for (const { part, order, x, y } of rows) {
      const arrived = kit.entry(context, order, 3);
      kit.place(part.object, content.x + x, top + y + (1 - arrived) * rise);
      fade(part.object, arrived);
    }
  }

  return { object: group, update };
}
