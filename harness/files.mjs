import { realpath, stat } from 'node:fs/promises';
import { isAbsolute, relative, resolve, sep } from 'node:path';

export function isInside(directory, path) {
  const subpath = relative(directory, path);
  return subpath && subpath !== '..' && !subpath.startsWith(`..${sep}`) && !isAbsolute(subpath);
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
