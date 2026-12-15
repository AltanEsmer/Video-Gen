import { sampleMotion, validateMotion } from '../../harness/view/motion.mjs';

const sequence = [
  ['score', 'digits', 'spill', 'glide'],
  ['counter', 'produce', 'rise'],
  ['plaque', 'settle'],
];

const sounds = new Set(['score', 'digits', 'counter', 'produce', 'plaque']);

function requireRamp(motion, label) {
  if (sampleMotion(motion, 0) !== 0 || sampleMotion(motion, 1) !== 1) {
    throw Error(`${label} motion must start at 0 and finish at 1`);
  }
}

export function validateAnimatic(beats) {
  if (beats.length < sequence.length) throw Error(`Beat ${beats.length + 1} is missing from Lantern`);
  if (beats.length > sequence.length) throw Error('Beat 4 is outside the three-beat Lantern film');
  for (const [index, beat] of beats.entries()) {
    const label = `Beat ${index + 1} (${beat.title})`;
    if (!beat.motion) throw Error(`${label} requires a motion`);
    requireRamp(beat.motion, label);
    let previous;
    for (const id of sequence[index]) {
      const events = beat.cues.filter(event => event.id === id);
      if (events.length !== 1) throw Error(`${label} requires exactly one ${id} cue`);
      const [event] = events;
      if (previous && event.frame <= previous.frame) {
        throw Error(`${label} cue ${id} must fall at least one frame after ${previous.id}`);
      }
      if (sounds.has(id)) {
        if (!event.asset) throw Error(`${label} cue ${id} requires a sound asset`);
        const kind = id === 'score' ? 'bed' : 'transient';
        if (event.kind !== kind) throw Error(`${label} cue ${id} requires sound kind ${kind}`);
      }
      previous = event;
    }
  }
}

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

export function validateCut(beats) {
  validateAnimatic(beats);
  for (const [index, id] of [[0, 'glide'], [1, 'produce'], [1, 'rise']]) {
    const { motion, stagger } = beats[index].cues.find(cue => cue.id === id);
    const label = `Beat ${index + 1} ${id} cue`;
    const error = motion === undefined ? 'requires a motion' : validateMotion(motion);
    if (error) throw Error(`${label} ${error}`);
    if (id === 'produce') requireStagger(stagger, label);
    else requireRamp(motion, label);
  }
}
