import { readFile } from 'node:fs/promises';
import { relative, sep } from 'node:path';
import { pathToFileURL } from 'node:url';
import { isRecord, resolveLocalFile } from './files.mjs';
import { sampleMotion, validateMotion } from './view/motion.mjs';

const manifestName = 'film.json';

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

  const scene = await resolveLocalFile(directory, film.scene);
  if (!scene) throw new Error(`${label} scene must be a file inside the film folder`);

  let validate;
  if (film.validation !== undefined) {
    const validation = await resolveLocalFile(directory, film.validation);
    if (!validation) throw new Error(`${label} validation must be a file inside the film folder`);
    ({ validate } = await import(pathToFileURL(validation)));
  }

  return {
    directory,
    scene: relative(directory, scene).split(sep).join('/'),
    requiredAssets: film.requiredAssets ?? [],
    validate: beats => validate?.(beats, { sampleMotion, validateMotion }),
  };
}
