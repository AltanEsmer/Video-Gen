import { readFile, realpath, stat } from 'node:fs/promises';
import { isAbsolute, relative, resolve, sep } from 'node:path';

export function isInside(directory, path) {
  const subpath = relative(directory, path);
  return subpath && subpath !== '..' && !subpath.startsWith(`..${sep}`) && !isAbsolute(subpath);
}

// The label that errors give a beat: its number and its title.
export function beatLabel(beat, index) {
  return `Beat ${index + 1} (${beat.title})`;
}

// A JSON file, or an error that names it. `name` is how the error calls it.
export async function readJson(path, name) {
  try {
    return JSON.parse(await readFile(path, 'utf8'));
  } catch (error) {
    throw new Error(`Cannot read ${name}. ${error.message}`);
  }
}

// The first key of a record that is not among the allowed keys, or undefined.
export function findUnknown(record, allowed) {
  const known = new Set(allowed);
  return Object.keys(record).find(key => !known.has(key));
}

export function isRecord(value) {
  return value !== null && typeof value === 'object' && !Array.isArray(value);
}

// The real path of a file named by a relative path, or null when the name
// is not a file or resolves outside the directory, including through a link.
export async function resolveLocalFile(directory, path) {
  if (typeof path !== 'string' || !path.trim() || isAbsolute(path)) return null;
  const asset = await realpath(resolve(directory, path)).catch(() => null);
  if (!asset || !isInside(directory, asset)) return null;
  return (await stat(asset).catch(() => null))?.isFile() ? asset : null;
}
