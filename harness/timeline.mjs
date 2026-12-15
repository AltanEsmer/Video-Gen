import { readFile, realpath, stat } from 'node:fs/promises';
import { dirname, extname, isAbsolute, relative, resolve, sep } from 'node:path';

import { validateAnimatic, validateCut } from '../films/esmer-market/validate-animatic.mjs';
import { validateMotion } from './view/motion.mjs';

export const FPS = 30;

const films = new Map([
  ['esmer-market', {
    scene: 'films/esmer-market/end-card.mjs',
    requiredAssets: ['logo', 'fontLatin', 'fontLatinExtended'],
  }],
  ['esmer-market-lantern', {
    scene: 'films/esmer-market/style/lantern.mjs',
    requiredAssets: ['logo', 'fontLatin', 'fontLatinExtended'],
  }],
  ['esmer-market-animatic', {
    scene: 'films/esmer-market/animatic.mjs',
    validate: validateAnimatic,
    requiredAssets: ['logo', 'fontLatin', 'fontLatinExtended'],
  }],
  ['esmer-market-cut', {
    scene: 'films/esmer-market/cut.mjs',
    validate: validateCut,
    requiredAssets: ['logo', 'fontLatin', 'fontLatinExtended'],
  }],
  ['esmer-market-enamel', {
    scene: 'films/esmer-market/style/enamel.mjs',
    requiredAssets: ['logo', 'fontLatin', 'fontLatinExtended'],
  }],
  ['motion-study', { scene: 'films/motion-study/scene.mjs', requiredAssets: [] }],
]);

export function isInside(directory, path) {
  const subpath = relative(directory, path);
  return subpath && subpath !== '..' && !subpath.startsWith(`..${sep}`) && !isAbsolute(subpath);
}

function isRecord(value) {
  return value !== null && typeof value === 'object' && !Array.isArray(value);
}

async function resolveLocalFile(directory, path) {
  if (typeof path !== 'string' || !path.trim() || isAbsolute(path)) return null;
  const asset = await realpath(resolve(directory, path)).catch(() => null);
  if (!asset || !isInside(directory, asset)) return null;
  return (await stat(asset).catch(() => null))?.isFile() ? asset : null;
}

async function resolveAssets(directory, assets, required, label) {
  if (!isRecord(assets)) throw new Error('Timeline assets must map names to relative file paths');
  for (const name of required) {
    if (!Object.hasOwn(assets, name)) throw new Error(`${label}: missing asset ${name}`);
  }
  const paths = Object.create(null);
  for (const [name, path] of Object.entries(assets)) {
    if (!/^[\w-]+$/.test(name) || typeof path !== 'string' || isAbsolute(path)) {
      throw new Error(`${label}: invalid asset ${name}. Use a name and a relative file path`);
    }
    const asset = await resolveLocalFile(directory, path);
    if (!asset) throw new Error(`${label}: missing asset ${name} at ${path}`);
    paths[name] = asset;
  }
  return paths;
}

const artLicences = new Set([
  'Original', 'CC0-1.0', 'CC-BY-1.0', 'CC-BY-2.0', 'CC-BY-2.5', 'CC-BY-3.0', 'CC-BY-4.0',
]);
const fontExtensions = new Set(['.woff', '.woff2', '.otf', '.ttf']);

async function validateCredits(directory, assets) {
  const path = await resolveLocalFile(directory, 'credits.json');
  if (!path) throw new Error('Missing credits.json next to the timeline');
  let credits;
  try {
    credits = JSON.parse(await readFile(path, 'utf8'));
  } catch (error) {
    throw new Error(`Cannot read credits.json. ${error.message}`);
  }
  if (!Array.isArray(credits?.assets)) throw new Error('credits.json assets must be an array');

  const credited = new Set();
  for (const entry of credits.assets) {
    const file = await resolveLocalFile(directory, entry?.path);
    if (!file) throw new Error(`Missing credited file ${entry?.path ?? '(no path)'}`);
    if (credited.has(file)) throw new Error(`Duplicate credit for ${entry.path}`);
    credited.add(file);
    if (typeof entry.source !== 'string' || !entry.source.trim() ||
        typeof entry.author !== 'string' || !entry.author.trim()) {
      throw new Error(`Credit for ${entry.path} requires a source and author`);
    }

    const fontLicence = entry.licence === 'OFL-1.1' && fontExtensions.has(extname(file).toLowerCase());
    if (!artLicences.has(entry.licence) && !fontLicence) {
      throw new Error(`Unsupported licence for ${entry.path}: ${entry.licence ?? '(missing)'}`);
    }
    if ((fontLicence || entry.licenceFile !== undefined) &&
        !(await resolveLocalFile(directory, entry.licenceFile))) {
      throw new Error(`Missing licence file for ${entry.path}`);
    }
  }

  for (const [name, file] of Object.entries(assets)) {
    if (!credited.has(file)) throw new Error(`Asset ${name} is missing from credits.json`);
  }
}

function resolveCues(beat, label, startFrame, frameCount) {
  if (beat.cues === undefined) return [];
  if (!Array.isArray(beat.cues)) throw new Error(`${label} cues must be an array`);
  return beat.cues.map((cue, index) => {
    const cueLabel = `${label} cue ${index + 1}`;
    const time = cue?.time;
    if (!Number.isFinite(time) || time < 0 || time >= beat.duration) {
      throw new Error(`${cueLabel} time is outside its beat`);
    }
    const offset = Math.round(time * FPS);
    if (offset >= frameCount) {
      throw new Error(`${cueLabel} rounds outside its beat`);
    }
    return { ...cue, frame: startFrame + offset };
  });
}

export async function readTimeline(path) {
  let timeline;
  try {
    timeline = JSON.parse(await readFile(path, 'utf8'));
  } catch (error) {
    throw new Error(`Cannot read timeline ${path}. ${error.message}`);
  }
  const film = films.get(timeline?.film);
  if (!film) throw new Error('Timeline must name a registered film');
  if (!Array.isArray(timeline.beats) || timeline.beats.length === 0) {
    throw new Error('Timeline must contain at least one beat');
  }

  let frames = 0;
  const beats = timeline.beats.map((beat, index) => {
    const number = `Beat ${index + 1}`;
    if (typeof beat?.title !== 'string' || !beat.title.trim()) {
      throw new Error(`${number} title must be a nonempty string`);
    }
    const label = `${number} (${beat.title})`;
    if (!Number.isFinite(beat.duration) || beat.duration <= 0) {
      throw new Error(`${label} duration must be positive`);
    }
    const frameCount = Math.round(beat.duration * FPS);
    if (beat.duration < 1 / FPS) {
      throw new Error(`${label} duration must be at least one frame`);
    }
    const motionProblem = validateMotion(beat.motion);
    if (motionProblem) throw new Error(`${label} ${motionProblem}`);
    if (beat.text !== undefined && (!Array.isArray(beat.text) || beat.text.some(line => typeof line !== 'string'))) {
      throw new Error(`${label} text must be an array of strings`);
    }
    const startFrame = frames;
    const cues = resolveCues(beat, label, startFrame, frameCount);
    frames += frameCount;
    if (frames > 15 * FPS) throw new Error(`${label} makes the timeline longer than 15 seconds`);
    return { ...beat, startFrame, frameCount, cues };
  });
  film.validate?.(beats);
  const directory = await realpath(dirname(resolve(path)));
  const label = beats.map((beat, index) => `Beat ${index + 1} (${beat.title})`).join(', ');
  const assets = await resolveAssets(directory, timeline.assets === undefined ? {} : timeline.assets, film.requiredAssets, label);
  await validateCredits(directory, assets);
  return { scene: film.scene, beats, assets, frames };
}

export function getFrameRange(timeline, beatNumber) {
  if (beatNumber === undefined) return { startFrame: 0, frameCount: timeline.frames };
  const index = Number(beatNumber) - 1;
  if (!Number.isInteger(index) || !timeline.beats[index]) throw new Error('Beat number is out of range');
  return timeline.beats[index];
}
