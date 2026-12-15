import { readFile, realpath, stat } from 'node:fs/promises';
import { dirname, isAbsolute, relative, resolve, sep } from 'node:path';

import { validateMotion } from './view/motion.mjs';

export const FPS = 30;

const films = new Map([
  ['esmer-market', 'films/esmer-market/end-card.mjs'],
  ['motion-study', 'films/motion-study/scene.mjs'],
]);

export function isInside(directory, path) {
  const subpath = relative(directory, path);
  return subpath && subpath !== '..' && !subpath.startsWith(`..${sep}`) && !isAbsolute(subpath);
}

async function resolveAssets(directory, assets) {
  const paths = {};
  for (const [name, path] of Object.entries(assets)) {
    if (!/^[\w-]+$/.test(name) || typeof path !== 'string' || isAbsolute(path)) {
      throw new Error(`Invalid asset ${name}. Use a name and a relative file path`);
    }
    const asset = await realpath(resolve(directory, path)).catch(() => null);
    if (!asset || !isInside(directory, asset) || !(await stat(asset)).isFile()) {
      throw new Error(`Missing asset ${name} at ${path}`);
    }
    paths[name] = asset;
  }
  return paths;
}

export async function readTimeline(path) {
  let timeline;
  try {
    timeline = JSON.parse(await readFile(path, 'utf8'));
  } catch (error) {
    throw new Error(`Cannot read timeline ${path}. ${error.message}`);
  }
  const scene = films.get(timeline?.film);
  if (!scene) throw new Error('Timeline must name a registered film');
  if (!Array.isArray(timeline.beats) || timeline.beats.length === 0) {
    throw new Error('Timeline must contain at least one beat');
  }

  let frames = 0;
  const beats = timeline.beats.map((beat, index) => {
    const label = `Beat ${index + 1}`;
    if (typeof beat?.title !== 'string' || !beat.title.trim()) {
      throw new Error(`${label} title must be a nonempty string`);
    }
    const frameCount = Math.round(beat.duration * FPS);
    if (!Number.isFinite(beat.duration) || beat.duration < 1 / FPS || !Number.isSafeInteger(frameCount)) {
      throw new Error(`${label} duration must be at least one frame`);
    }
    const motionProblem = validateMotion(beat.motion);
    if (motionProblem) throw new Error(`${label} (${beat.title}) ${motionProblem}`);
    const startFrame = frames;
    frames += frameCount;
    if (!Number.isSafeInteger(frames)) throw new Error(`${label} makes the timeline too long`);
    return { ...beat, startFrame, frameCount };
  });
  const directory = await realpath(dirname(resolve(path)));
  const assets = await resolveAssets(directory, timeline.assets ?? {});
  return { scene, beats, assets, frames };
}
