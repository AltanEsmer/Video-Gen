import { isRecord } from './files.mjs';

const size = (width, height) => ({ width, height });

// Each format, named by its aspect ratio, with the picture each profile
// draws of it in pixels and its safe area: how far a platform's controls
// reach in from each edge, in frame units. Add a format here.
//
// The frame that scenes lay out in is the preview's picture. Both profiles
// draw that frame, and the master draws it with more pixels.
//
// PROVISIONAL insets, to be confirmed on the series reference board.
//
// 9:16: Meta's guidance for 9:16 Reels keeps the top 14 %, the bottom 35 %
// and 6 % at each side free of text and logos (Meta Ads Guide, Instagram
// Reels placements). It is quoted from memory, was not re-read when this was
// written on 21 December 2026, and is rounded up here to whole frame units.
//
// 4:5, 1:1 and 16:9: NO SOURCE. These are placeholder margins entered on
// 21 December 2026 so that the formats can be drawn and checked: about 7 %
// at the top and bottom of 4:5, 6 % all round 1:1, and for 16:9 a tenth at
// the top, 15 % at the bottom for a player's controls and 5 % at each side.
// Replace them with insets from a cited platform guide before a film in one
// of these formats is delivered.
export const formats = new Map([
  ['9:16', {
    pictures: { preview: size(720, 1280), master: size(1080, 1920) },
    safeArea: { top: 180, right: 44, bottom: 448, left: 44 },
  }],
  ['4:5', {
    pictures: { preview: size(720, 900), master: size(1080, 1350) },
    safeArea: { top: 64, right: 44, bottom: 64, left: 44 },
  }],
  ['1:1', {
    pictures: { preview: size(720, 720), master: size(1080, 1080) },
    safeArea: { top: 44, right: 44, bottom: 44, left: 44 },
  }],
  ['16:9', {
    pictures: { preview: size(1280, 720), master: size(1920, 1080) },
    safeArea: { top: 72, right: 64, bottom: 108, left: 64 },
  }],
]);

// The format of a film that declares none.
export const defaultFormat = '9:16';

const names = [...formats.keys()].join(', ');
const frameOf = format => format.pictures.preview;

// The formats a film declares in its manifest, in its own order. The first
// is the one it renders in when the command names none.
export function readFormats(declared, label) {
  if (declared === undefined) return [defaultFormat];
  if (!Array.isArray(declared) || declared.length === 0) {
    throw new Error(`${label} formats must list one or more of ${names}`);
  }
  const unknown = declared.find(name => !formats.has(name));
  if (unknown !== undefined) {
    throw new Error(`${label} formats names unknown format ${JSON.stringify(unknown)}. Formats: ${names}`);
  }
  const repeated = declared.find((name, index) => declared.indexOf(name) !== index);
  if (repeated !== undefined) throw new Error(`${label} formats names ${repeated} twice`);
  return declared;
}

// The picture a profile draws of a timeline: the profile with the size of
// the chosen format in pixels, the format's name and the frame its scenes
// lay out in. Without a request the format is the first its film declares.
export function getPicture(profile, timeline, requested) {
  const name = requested ?? timeline.formats[0];
  if (!formats.has(name)) throw new Error(`Unknown format: ${name}. Formats: ${names}`);
  if (!timeline.formats.includes(name)) {
    throw new Error(`Film "${timeline.film}" does not support format ${name}. It supports ${timeline.formats.join(', ')}`);
  }
  const format = formats.get(name);
  return { ...profile, ...format.pictures[profile.name], format: name, frame: frameOf(format) };
}

const sides = ['top', 'right', 'bottom', 'left'];

// The safe area of every format for one film. A manifest may replace any
// inset of a format: "safeArea": { "9:16": { "bottom": 320 } }.
export function readSafeAreas(overrides, label) {
  if (overrides !== undefined && !isRecord(overrides)) {
    throw new Error(`${label} safeArea must map formats to their insets`);
  }
  const unknown = Object.keys(overrides ?? {}).find(name => !formats.has(name));
  if (unknown !== undefined) {
    throw new Error(`${label} safeArea names unknown format "${unknown}". Formats: ${names}`);
  }

  const safeAreas = {};
  for (const [name, format] of formats) {
    const { safeArea } = format;
    const frame = frameOf(format);
    const insets = overrides && Object.hasOwn(overrides, name) ? overrides[name] : {};
    const place = `${label} safeArea ${name}`;
    if (!isRecord(insets)) {
      throw new Error(`${place} must be an object with top, right, bottom or left insets`);
    }
    const stray = Object.keys(insets).find(side => !sides.includes(side));
    if (stray !== undefined) throw new Error(`${place} has unknown inset "${stray}"`);
    const wrong = Object.keys(insets).find(side => !Number.isFinite(insets[side]) || insets[side] < 0);
    if (wrong !== undefined) throw new Error(`${place} inset "${wrong}" must be a number of frame units, 0 or more`);

    const merged = { ...safeArea, ...insets };
    if (merged.left + merged.right >= frame.width || merged.top + merged.bottom >= frame.height) {
      throw new Error(`${place} leaves no room inside the ${frame.width} × ${frame.height} frame`);
    }
    safeAreas[name] = merged;
  }
  return safeAreas;
}
