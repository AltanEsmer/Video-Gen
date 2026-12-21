import * as THREE from 'three';
import { sampleMotion } from '../motion.mjs';
import { fade } from './fade.mjs';
import { resolveSettings } from './settings.mjs';
import { createText } from './text.mjs';

const clamp = (value, min, max) => Math.min(max, Math.max(min, value));

// Each font file gets a family of its own. Type names every file of the
// chosen weight in order, so a glyph missing from one subset comes from the
// next file and the family list never names a font outside the brand kit.
// Each file comes with the ranges of characters it has glyphs for.
async function loadFonts(fonts, assets) {
  const loaded = [];
  for (const { weight, files } of fonts) {
    const families = [];
    for (const [index, { path, asset, glyphs }] of files.entries()) {
      const family = `brand-kit-${weight}-${index}`;
      const face = new FontFace(family, `url("${assets[asset]}")`, { weight: String(weight) });
      try {
        document.fonts.add(await face.load());
      } catch {
        throw new Error(`Brand kit font ${path} cannot be loaded`);
      }
      if (!glyphs) throw new Error(`Brand kit font ${path} has no character map the kit can read`);
      families.push(`"${family}"`);
    }
    loaded.push({ weight, family: families.join(', '), glyphs: files.flatMap(({ glyphs }) => glyphs) });
  }
  return loaded;
}

async function loadLogo({ path, asset }, assets) {
  const logo = new Image();
  logo.src = assets[asset];
  try {
    await logo.decode();
  } catch {
    throw new Error(`Brand kit logo ${path} cannot be decoded`);
  }
  return logo;
}

function roundedRect(width, height, radius) {
  const outline = new THREE.Shape();
  outline.moveTo(radius, 0);
  outline.lineTo(width - radius, 0);
  outline.absarc(width - radius, -radius, radius, Math.PI / 2, 0, true);
  outline.lineTo(width, -height + radius);
  outline.absarc(width - radius, -height + radius, radius, 0, -Math.PI / 2, true);
  outline.lineTo(radius, -height);
  outline.absarc(radius, -height + radius, radius, -Math.PI / 2, -Math.PI, true);
  outline.lineTo(0, -radius);
  outline.absarc(radius, -radius, radius, Math.PI, Math.PI / 2, true);
  return outline;
}

// What a scene draws kit components with: the brand kit's loaded fonts and
// logo, its colours with the timeline's accent, and the frame to lay out in.
// Lengths are in frame units with the origin at the top left of the frame.
export async function createKit({ brand, accent, frame, safeArea, width, assets, fps }) {
  if (!brand) throw new Error('The kit needs a brand kit. Save brand.json in the film folder');
  const fonts = await loadFonts(brand.fonts, assets);
  const logo = await loadLogo(brand.logo, assets);
  const margin = brand.spacing * 2;
  // The brand kit's fonts of the weight nearest the one asked for.
  const nearest = weight => fonts.reduce((best, font) => (
    Math.abs(font.weight - weight) < Math.abs(best.weight - weight) ? font : best
  ));
  // The frame without the given insets.
  const within = ({ top, right, bottom, left }) => ({
    x: left, y: top, width: frame.width - left - right, height: frame.height - top - bottom,
  });
  const reach = side => Math.max(margin, safeArea[side]);

  const kit = {
    frame,
    // The film's frame rate, for components that play footage.
    fps,
    // The part of the frame that the platform's controls do not cover.
    safeArea: within(safeArea),
    // The box that components place type and logos in: inside the safe area
    // and never nearer an edge of the frame than two spacing units.
    content: within({ top: reach('top'), right: reach('right'), bottom: reach('bottom'), left: reach('left') }),
    // Output pixels per frame unit: 1 at preview, more at master.
    density: width / frame.width,
    colours: { ...brand.colours, accent: brand.colours.accents[accent] },
    spacing: brand.spacing,
    cornerRadius: brand.cornerRadius,
    motion: brand.motion,
    logo,
    // The timeline's assets by name, as addresses the page can load.
    assets,

    // The CSS font for a size, at the brand kit's weight nearest the one asked for.
    font(weight, size) {
      const font = nearest(weight);
      return `${font.weight} ${size}px ${font.family}`;
    },

    // Whether the fonts that draw a weight have a glyph for a character.
    hasGlyph(weight, character) {
      const code = character.codePointAt(0);
      return nearest(weight).glyphs.some(([first, last]) => code >= first && code <= last);
    },

    text: options => createText(kit, options),

    rect({ width, height, colour, radius = 0 }) {
      const geometry = new THREE.ShapeGeometry(roundedRect(width, height, Math.min(radius, width / 2, height / 2)), 16);
      const object = new THREE.Mesh(geometry, new THREE.MeshBasicMaterial({ color: colour, transparent: true }));
      return { object, width, height };
    },

    // Put an object's origin at a point of the frame, measured from the top left.
    place(object, x, y, z = 0) {
      object.position.set(x, -y, z);
    },

    camera() {
      const camera = new THREE.OrthographicCamera(0, frame.width, 0, -frame.height, 0.1, 100);
      camera.position.z = 50;
      return camera;
    },

    // How far the element at an index has come in: 0 before it enters, 1 at
    // rest, beyond 1 when the motion overshoots. A beat's own motion replaces
    // the brand kit's entry motion. Later elements start after the brand
    // kit's stagger delay, unless the motion is stagger, which carries its own.
    // A component that knows how many elements it has passes the count, and
    // the delay is shortened so that the last element starts no later than
    // nine tenths of the way through the entry and every element is fully in
    // when the entry ends.
    entry({ beat, beatTime }, index = 0, count = index + 1) {
      const motion = beat.motion ?? brand.motion.entry;
      const progress = clamp(beatTime / brand.motion.duration, 0, 1);
      const reach = delay => (count > 1 ? Math.min(delay, 0.9 / (count - 1)) : delay);
      if (motion.name === 'stagger') {
        return sampleMotion({ ...motion, delay: reach(motion.delay ?? 0.15) }, progress, index);
      }
      const delay = Math.min(index * reach(brand.motion.stagger), 0.9);
      return sampleMotion(motion, (progress - delay) / (1 - delay));
    },

    // Brings an object in with the entry of the element at an index: it
    // rises from two spacing units below its place at (x, y) while it fades in.
    enter(object, x, y, context, index = 0, count = index + 1) {
      const arrived = kit.entry(context, index, count);
      kit.place(object, x, y + (1 - arrived) * brand.spacing * 2);
      fade(object, arrived);
    },

    // The component a beat names, built and measured before the first frame,
    // or null for a beat without one. A component reports a problem with its
    // content as an error, and the beat's label is added here.
    async component(beat, index) {
      if (!beat.component) return null;
      const { settings, create } = await import(`./components/${beat.component.name}.mjs`);
      try {
        return await create(kit, resolveSettings(settings, beat.component), beat);
      } catch (error) {
        throw new Error(`Beat ${index + 1} (${beat.title}) ${error.message}`);
      }
    },
  };
  return kit;
}
