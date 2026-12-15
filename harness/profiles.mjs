export const profiles = new Map([
  ['preview', { name: 'preview', width: 720, height: 1280, shutterSamples: 1 }],
  ['master', { name: 'master', width: 1080, height: 1920, shutterSamples: 3 }],
]);

export function getProfile(name) {
  const profile = profiles.get(name);
  if (!profile) throw new Error(`Unknown profile: ${name}`);
  return profile;
}
