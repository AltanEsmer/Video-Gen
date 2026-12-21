import { readFile, realpath } from 'node:fs/promises';
import { dirname, resolve } from 'node:path';

import { resolveAssets, validateCredits } from './assets.mjs';
import { readKit } from './kit.mjs';
import { readFilm } from './manifest.mjs';
import { validateMotion } from './view/motion.mjs';

export const FPS = 30;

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

// The profile is the one the timeline is read for. A template may be read
// for the preview, and the master profile is for delivery.
export async function readTimeline(path, profile) {
  let timeline;
  try {
    timeline = JSON.parse(await readFile(path, 'utf8'));
  } catch (error) {
    throw new Error(`Cannot read timeline ${path}. ${error.message}`);
  }
  const directory = await realpath(dirname(resolve(path)));
  const film = await readFilm(directory, timeline?.film);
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
    if (frames > film.maxDuration * FPS) {
      throw new Error(`${label} makes the timeline longer than ${film.maxDuration} seconds`);
    }
    return { ...beat, startFrame, frameCount, cues };
  });
  film.validate(beats);
  const label = beats.map((beat, index) => `Beat ${index + 1} (${beat.title})`).join(', ');
  const named = await resolveAssets(directory, timeline.assets === undefined ? {} : timeline.assets, film.requiredAssets, label);
  const kit = await readKit(directory, timeline, film, beats, { assets: named, delivery: profile?.name === 'master' });
  const assets = { ...named, ...kit.assets };
  await validateCredits(directory, assets);
  return {
    directory, scene: film.scene, kitScene: film.kitScene, beats, assets, frames,
    loudness: film.loudness,
    film: timeline.film,
    formats: film.formats,
    safeAreas: film.safeAreas,
    ...kit.settings,
  };
}

export function getFrameRange(timeline, beatNumber) {
  if (beatNumber === undefined) return { startFrame: 0, frameCount: timeline.frames };
  const index = Number(beatNumber) - 1;
  if (!Number.isInteger(index) || !timeline.beats[index]) throw new Error('Beat number is out of range');
  return timeline.beats[index];
}
