import { readFile } from 'node:fs/promises';
import { extname, isAbsolute } from 'node:path';
import { isRecord, resolveLocalFile } from './files.mjs';

export async function resolveAssets(directory, assets, required, label) {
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

export async function validateCredits(directory, assets) {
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
