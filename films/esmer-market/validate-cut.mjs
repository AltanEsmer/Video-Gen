import { requireRamp, validate as validateAnimatic } from './validate-animatic.mjs';

function requireStagger(stagger, label) {
  const { delay, duration } = stagger ?? {};
  if (!Number.isFinite(delay) || delay < 0 || delay >= 1) {
    throw Error(`${label} stagger delay must be in [0, 1)`);
  }
  if (!Number.isFinite(duration) || duration <= 0 || duration > 1) {
    throw Error(`${label} stagger duration must be in (0, 1]`);
  }
  // The ninth leaf must finish by the rise cue.
  if (8 * delay + duration > 1) throw Error(`${label} stagger runs past rise`);
}

export function validate(beats, vocabulary) {
  const { sampleMotion, validateMotion } = vocabulary;
  validateAnimatic(beats, vocabulary);
  for (const [index, id] of [[0, 'glide'], [1, 'produce'], [1, 'rise']]) {
    const { motion, stagger } = beats[index].cues.find(cue => cue.id === id);
    const label = `Beat ${index + 1} ${id} cue`;
    const error = motion === undefined ? 'requires a motion' : validateMotion(motion);
    if (error) throw Error(`${label} ${error}`);
    if (id === 'produce') requireStagger(stagger, label);
    else requireRamp(motion, label, sampleMotion);
  }
}
