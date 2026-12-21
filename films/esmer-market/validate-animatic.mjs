const sequence = [
  ['score', 'digits', 'spill', 'glide'],
  ['counter', 'produce', 'rise'],
  ['plaque', 'settle'],
];

const sounds = new Set(['score', 'digits', 'counter', 'produce', 'plaque']);

export function requireRamp(motion, label, sampleMotion) {
  if (sampleMotion(motion, 0) !== 0 || sampleMotion(motion, 1) !== 1) {
    throw Error(`${label} motion must start at 0 and finish at 1`);
  }
}

// The harness supplies its motion vocabulary, so this folder imports nothing outside itself.
export function validate(beats, { sampleMotion }) {
  if (beats.length < sequence.length) throw Error(`Beat ${beats.length + 1} is missing from Lantern`);
  if (beats.length > sequence.length) throw Error('Beat 4 is outside the three-beat Lantern film');
  for (const [index, beat] of beats.entries()) {
    const label = `Beat ${index + 1} (${beat.title})`;
    if (!beat.motion) throw Error(`${label} requires a motion`);
    requireRamp(beat.motion, label, sampleMotion);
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
