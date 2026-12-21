import { isRecord } from './files.mjs';
import { frame } from './profiles.mjs';

// Each format with the frame its scenes lay out in and its safe area: how far
// a platform's controls reach in from each edge, in frame units. Add a format
// here.
//
// PROVISIONAL insets, to be confirmed on the series reference board: Meta's
// guidance for 9:16 Reels keeps the top 14 %, the bottom 35 % and 6 % at each
// side free of text and logos (Meta Ads Guide, Instagram Reels placements).
// It is quoted from memory, was not re-read when this was written on
// 21 December 2026, and is rounded up here to whole frame units.
export const formats = new Map([
  ['9:16', { frame, safeArea: { top: 180, right: 44, bottom: 448, left: 44 } }],
]);

// The format of a film that names none.
export const defaultFormat = '9:16';

const sides = ['top', 'right', 'bottom', 'left'];

// The safe area of every format for one film. A manifest may replace any
// inset of a format: "safeArea": { "9:16": { "bottom": 320 } }.
export function readSafeAreas(overrides, label) {
  if (overrides !== undefined && !isRecord(overrides)) {
    throw new Error(`${label} safeArea must map formats to their insets`);
  }
  const unknown = Object.keys(overrides ?? {}).find(name => !formats.has(name));
  if (unknown !== undefined) {
    throw new Error(`${label} safeArea names unknown format "${unknown}". Formats: ${[...formats.keys()].join(', ')}`);
  }

  const safeAreas = {};
  for (const [name, { frame, safeArea }] of formats) {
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
