import { isRecord } from './files.mjs';

// The loudness target a film may declare in its manifest: the integrated
// loudness of the full cut in LUFS and the tolerance around it in LU.
export function readLoudness(loudness, label) {
  if (loudness === undefined) return undefined;
  if (!isRecord(loudness)) throw new Error(`${label} loudness must be an object with a target and a tolerance`);
  const unknown = Object.keys(loudness).find(setting => setting !== 'target' && setting !== 'tolerance');
  if (unknown) throw new Error(`${label} loudness has unknown setting "${unknown}"`);
  const { target, tolerance } = loudness;
  if (!Number.isFinite(target) || target < -40 || target > -5) {
    throw new Error(`${label} loudness target must be between −40 and −5 LUFS`);
  }
  if (!Number.isFinite(tolerance) || tolerance <= 0 || tolerance > 5) {
    throw new Error(`${label} loudness tolerance must be above 0 and at most 5 LU`);
  }
  return { target, tolerance };
}

export function assertLoudness(integrated, { target, tolerance }) {
  // The meter reports tenths, so allow for rounding in the subtraction.
  if (Math.abs(integrated - target) > tolerance + 1e-9) {
    throw new Error(`Integrated loudness ${integrated.toFixed(1)} LUFS is outside the target of ${target} LUFS ± ${tolerance} LU`);
  }
}
