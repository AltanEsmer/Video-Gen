import { readFile } from 'node:fs/promises';
import { relative, sep } from 'node:path';
import { pathToFileURL } from 'node:url';
import { isRecord, resolveLocalFile } from './files.mjs';
import { readFormats, readSafeAreas } from './formats.mjs';
import { readLoudness } from './loudness.mjs';
import { sampleMotion, validateMotion } from './view/motion.mjs';

const manifestName = 'film.json';
const settings = new Set(['scene', 'validation', 'requiredAssets', 'maxDuration', 'loudness', 'safeArea', 'formats']);
// Seconds a film may run when its manifest states no maximum, and the most a manifest may ask for.
const defaultMaxDuration = 15;
const maxDurationCeiling = 60;

async function readManifest(directory) {
  const path = await resolveLocalFile(directory, manifestName);
  if (!path) throw new Error(`Missing ${manifestName} next to the timeline`);
  let manifest;
  try {
    manifest = JSON.parse(await readFile(path, 'utf8'));
  } catch (error) {
    throw new Error(`Cannot read ${manifestName}. ${error.message}`);
  }
  if (!isRecord(manifest?.films)) throw new Error(`${manifestName} films must map film names to their declarations`);
  return manifest.films;
}

// Scenes the kit offers, by the name a manifest gives in place of a scene module.
const kitScenes = new Map([['kit:standard', '/harness/view/kit/scene.mjs']]);

// The film a timeline names, as declared by the film manifest in the
// timeline's own folder. Modules are loaded from inside that folder only.
export async function readFilm(directory, name) {
  if (typeof name !== 'string' || !name.trim()) throw new Error('Timeline must name a film');
  const films = await readManifest(directory);
  if (!Object.hasOwn(films, name)) {
    throw new Error(`Timeline names film "${name}", which ${manifestName} next to it does not declare`);
  }
  const film = films[name];
  const label = `${manifestName} film "${name}"`;
  if (!isRecord(film)) throw new Error(`${label} must be an object`);
  const unknown = Object.keys(film).find(setting => !settings.has(setting));
  if (unknown) throw new Error(`${label} has unknown setting "${unknown}"`);

  const kitScene = kitScenes.get(film.scene);
  const scene = kitScene ? null : await resolveLocalFile(directory, film.scene);
  if (!kitScene && !scene) throw new Error(`${label} scene must be a file inside the film folder`);

  const requiredAssets = film.requiredAssets ?? [];
  if (!Array.isArray(requiredAssets) || requiredAssets.some(asset => typeof asset !== 'string')) {
    throw new Error(`${label} requiredAssets must be an array of asset names`);
  }

  const maxDuration = film.maxDuration === undefined ? defaultMaxDuration : film.maxDuration;
  if (!Number.isFinite(maxDuration) || maxDuration <= 0 || maxDuration > maxDurationCeiling) {
    throw new Error(`${label} maxDuration must be a number of seconds above 0 and at most ${maxDurationCeiling}`);
  }

  let validate;
  if (film.validation !== undefined) {
    const validation = await resolveLocalFile(directory, film.validation);
    if (!validation) throw new Error(`${label} validation must be a file inside the film folder`);
    try {
      ({ validate } = await import(pathToFileURL(validation)));
    } catch (error) {
      throw new Error(`${label} validation module cannot be loaded. ${error.message}`);
    }
    if (typeof validate !== 'function') {
      throw new Error(`${label} validation module must export a validate function`);
    }
  }

  return {
    scene: scene && relative(directory, scene).split(sep).join('/'),
    kitScene,
    requiredAssets,
    maxDuration,
    loudness: readLoudness(film.loudness, label),
    formats: readFormats(film.formats, label),
    safeAreas: readSafeAreas(film.safeArea, label),
    validate: beats => validate?.(beats, { sampleMotion, validateMotion }),
  };
}
