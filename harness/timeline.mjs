import { readFile, realpath, stat } from 'node:fs/promises';
import { dirname, isAbsolute, relative, resolve, sep } from 'node:path';

import { validateMotion } from './view/motion.mjs';

export const FPS = 30;

const films = new Map([
  ['esmer-market', {
    scene: 'films/esmer-market/end-card.mjs',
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

function validateCues(beat, label, frameCount) {
  if (beat.cues === undefined) return;
  if (!Array.isArray(beat.cues)) throw new Error(`${label} cues must be an array`);
  for (const [index, cue] of beat.cues.entries()) {
    const cueLabel = `${label} cue ${index + 1}`;
    const time = cue?.time;
    if (!Number.isFinite(time) || time < 0 || time >= beat.duration) {
      throw new Error(`${cueLabel} time is outside its beat`);
    }
    if (Math.round(time * FPS) >= frameCount) {
      throw new Error(`${cueLabel} rounds outside its beat`);
    }
  }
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
    validateCues(beat, label, frameCount);
    const startFrame = frames;
    frames += frameCount;
    if (frames > 15 * FPS) throw new Error(`${label} makes the timeline longer than 15 seconds`);
    return { ...beat, startFrame, frameCount };
  });
  const directory = await realpath(dirname(resolve(path)));
  const label = beats.map((beat, index) => `Beat ${index + 1} (${beat.title})`).join(', ');
  const assets = await resolveAssets(directory, timeline.assets === undefined ? {} : timeline.assets, film.requiredAssets, label);
  return { scene: film.scene, beats, assets, frames };
}
