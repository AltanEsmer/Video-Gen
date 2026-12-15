// Original guide recordings. Run with Node to regenerate the local FLACs.
import { spawnSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';

const rate = 48000;
const tau = 2 * Math.PI;
function recording(name, duration, play) {
  const pcm = new Float32Array(duration * rate * 2);
  function voice(start, length, pan, wave) {
    const offset = Math.round(start * rate);
    for (let i = 0; i < length * rate && offset + i < pcm.length / 2; i++) {
      const t = i / rate;
      const value = wave(t) * Math.min(1, (length - t) * 15, (duration - start - t) * 3);
      pcm[2 * (offset + i)] += value * Math.sqrt(1 - pan);
      pcm[2 * (offset + i) + 1] += value * Math.sqrt(1 + pan);
    }
  }
  play(voice);
  const output = fileURLToPath(new URL(name + '.flac', import.meta.url));
  const result = spawnSync('ffmpeg', ['-y', '-v', 'error', '-f', 'f32le', '-ar', String(rate),
    '-ac', '2', '-i', '-', '-sample_fmt', 's16', output], { input: pcm });
  if (result.status !== 0) throw Error(result.stderr.toString());
}

const hz = note => 440 * 2 ** ((note - 69) / 12);
recording('night', 13, voice => {
  // Felt keys with a quiet, detuned double and a single reflected tap.
  function key(time, note, volume, pan) {
    for (const echo of [0, 1]) {
      voice(time + echo * 0.375, 2.45, echo ? -pan : pan, t => {
        const phase = tau * hz(note) * t;
        const tone = Math.sin(phase + 0.5 * Math.exp(-7*t) * Math.sin(phase * 2)) +
          0.35 * Math.sin(phase * 1.003) + 0.15 * Math.sin(phase * 2.005);
        return volume * (echo ? 0.16 : 1) * (1 - Math.exp(-80*t)) * Math.exp(-1.9*t) * tone;
      });
    }
  }
  const chords = [
    [38, 57, 61, 64], [42, 57, 61, 66], [43, 59, 62, 69],
    [40, 55, 59, 66], [45, 55, 61, 64], [38, 57, 61, 66],
  ];
  chords.forEach(([bass, ...notes], bar) => {
    key(bar*2, bass, 0.115, 0);
    notes.forEach((note, i) => key(bar*2 + 0.035*i, note, 0.052, (i-1)*0.45));
    if (bar < 5) key(bar*2 + 1.25, bass+12, 0.067, -0.15);
  });
  for (const [time, note] of [[1,69],[1.75,73],[2.5,76],[3,73],[4.5,71],[5.25,69],
    [6,66],[6.75,64],[7,62],[8.5,64],[9.25,69],[10,66],[10.75,62]]) {
    key(time, note, 0.081, 0.23);
  }
});

for (const [name, note, pan] of [['switch',81,0], ['wood',62,-0.4], ['glass',69,0.38], ['bell',76,0]]) {
  recording(name, 1.6, voice => {
    let seed = 41;
    voice(0, 1.6, pan, t => {
      seed = (Math.imul(seed, 1664525) + 1013904223) >>> 0;
      const phase = tau * hz(note) * t;
      const knock = (seed / 2**32 - 0.5) * Math.exp(-290*t);
      const ring = Math.sin(phase) + 0.39*Math.sin(2.71*phase) + 0.16*Math.sin(4.1*phase);
      return (1 - Math.exp(-1200*t)) * (0.25*knock + 0.17*ring*Math.exp(-(name === 'wood' ? 23 : 5)*t));
    });
  });
}
