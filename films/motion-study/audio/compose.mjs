import { execFileSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';

const rate = 48000;
const tau = 2 * Math.PI;

function save(name, seconds, sample) {
  const count = Math.round(seconds * rate);
  const bytes = Buffer.alloc(count * 4);
  for (let i = 0; i < count; i++) {
    for (let channel = 0; channel < 2; channel++) {
      bytes.writeInt16LE(Math.round(32767 * sample(i / rate, channel)), (2 * i + channel) * 2);
    }
  }
  execFileSync('ffmpeg', [
    '-nostdin', '-v', 'error', '-f', 's16le', '-ar', String(rate), '-ac', '2',
    '-i', 'pipe:0', '-c:a', 'flac', fileURLToPath(new URL(name, import.meta.url)),
  ], { input: bytes });
}

save('tap.flac', 0.096, t => {
  const strike = Math.min(1, t / 0.002) * Math.exp(-t * 52);
  return strike * (0.32 * Math.sin(tau * (1150 * t - 1700 * t * t)) + 0.17 * Math.sin(tau * 2237 * t));
});

save('bed.flac', 2, (t, channel) => {
  const mix = [220, 261.63, 329.63].reduce((sum, hz, i) => {
    const age = Math.max(0, t - i * 0.07);
    const envelope = Math.min(1, age / 0.16) * Math.exp(-age * 0.9) * Math.min(1, (2 - t) / 0.25);
    return sum + 0.10 * Math.sin(tau * hz * age + channel * (i + 1) * 0.12) * envelope;
  }, 0);
  return mix;
});
