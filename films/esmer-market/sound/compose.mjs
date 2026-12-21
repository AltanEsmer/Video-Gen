// Original final recordings. Run with Node to regenerate the local FLACs.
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
// "After dusk" • felt piano, brushed pulse and a plucked answer in D major.
recording('night', 13, voice => {
  function key(at, note, level, pan, pluck = false) {
    for (const [delay, gain, position] of [[0, 1, pan], [0.048, 0.11, -pan], [0.375, 0.13, -pan]]) {
      voice(at + delay, 3.1, position, t => {
        const p = tau * hz(note) * t;
        const attack = 1 - Math.exp(-(pluck ? 360 : 84) * t);
        const body = Math.sin(p + (pluck ? 1.15 : 0.28) * Math.sin(2*p) * Math.exp(-13*t));
        const strings = 0.33 * Math.sin(p * 1.002) + 0.21 * Math.sin(2.003*p) * Math.exp(-2*t)
          + 0.12 * Math.sin(3.008*p) * Math.exp(-5*t);
        return gain * level * attack * Math.exp(-(pluck ? 2.8 : 1.55)*t) * (body + strings);
      });
    }
  }
  const chords = [
    [38, 57, 61, 64], [42, 57, 61, 66], [43, 59, 62, 69],
    [40, 55, 59, 66], [45, 55, 61, 64], [38, 57, 61, 66],
  ];
  chords.forEach(([bass, ...notes], bar) => {
    key(bar*2, bass, 0.136, 0);
    notes.forEach((note, i) => {
      key(bar*2 + 0.035*i, note, 0.057, (i-1)*0.55);
      // Slowly bowed pairs fill the space between attacks.
      for (const side of [-1, 1]) voice(bar*2, 2.7, side*0.68, t =>
        0.018 * Math.sin(Math.PI*t/2.7)**2 * Math.sin(tau*(hz(note)+side*0.54)*t));
    });
    if (bar < 5) key(bar*2 + 1.25, bass+12, 0.077, -0.15);
  });
  for (const [time, note] of [[1,69],[1.75,73],[2.5,76],[3,73],[4.5,71],[5.25,69],
    [6,66],[6.75,64],[7,62],[8.5,64],[9.25,69],[10,66],[10.75,62]]) {
    key(time, note, 0.098, 0.23, true);
  }
  for (let i = 0; i < 24; i++) {
    const off = i % 2;
    const start = 3 + i * 0.25 + off * 0.021;
    if (i % 4 === 0) voice(start, 0.4, 0, t =>
      0.078 * Math.sin(tau*(68*t + 1.7*(1-Math.exp(-45*t)))) * Math.exp(-13*t));
    brush(voice, start, off ? 0.41 : -0.31, off ? 0.013 : 0.023, 0.12);
  }
});

function brush(voice, at, pan, level, length) {
  let seed = 41;
  let previous = 0;
  voice(at, length, pan, t => {
    seed = (Math.imul(seed, 1664525) + 1013904223) >>> 0;
    const noise = seed / 2**32 - 0.5;
    previous += 0.46 * (noise - previous);
    return previous * level * Math.sin(Math.PI*t/length)**2;
  });
}

// Metal relay, hollow board, clink with leaf rustle and the shop door chime.
function strike(voice, at, note, pan, decay, volume, overtone) {
  voice(at, 1.9, pan, t => {
    const p = tau * hz(note) * t;
    const ring = Math.sin(p) + Math.exp(-8*t)*(0.42*Math.sin(overtone*p) + 0.23*Math.sin(4.14*p));
    return volume * (1 - Math.exp(-1650*t)) * Math.exp(-decay*t) * ring;
  });
}
recording('switch', 1.4, voice => {
  strike(voice, 0, 81, -0.08, 52, 0.19, 2.72);
  strike(voice, 0.047, 74, 0.09, 29, 0.096, 3.14);
  strike(voice, 0.12, 88, 0.25, 4.7, 0.038, 2.01);
});
recording('wood', 1, voice => {
  strike(voice, 0, 62, -0.35, 29, 0.21, 2.67);
  strike(voice, 0.077, 57, -0.28, 36, 0.091, 3.18);
  brush(voice, 0.038, -0.3, 0.052, 0.23);
});
recording('glass', 1.6, voice => {
  strike(voice, 0, 81, 0.41, 8, 0.139, 2.51);
  brush(voice, 0.01, 0.39, 0.072, 0.24);
  brush(voice, 0.18, 0.24, 0.046, 0.31);
});
recording('bell', 2.5, voice => {
  strike(voice, 0, 76, -0.16, 3.9, 0.153, 2.69);
  strike(voice, 0.156, 81, 0.26, 3.3, 0.076, 2.43);
  strike(voice, 0.37, 76, 0.39, 3.8, 0.033, 2.69);
});
