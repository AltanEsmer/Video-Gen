// Frames per second of every film.
export const FPS = 30;

// How a cut is drawn. The size of the picture comes from the format: see
// formats.mjs.
export const profiles = new Map([
  ['preview', { name: 'preview', shutterSamples: 1 }],
  ['master', { name: 'master', shutterSamples: 3 }],
]);

export function getProfile(name) {
  const profile = profiles.get(name);
  if (!profile) throw new Error(`Unknown profile: ${name}`);
  return profile;
}
