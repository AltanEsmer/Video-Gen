import { execFileSync, spawnSync } from 'node:child_process';
import { FPS } from './timeline.mjs';

export const SAMPLE_RATE = 48000;
const CHANNELS = 2;
const SAMPLES_PER_FRAME = SAMPLE_RATE / FPS;
const BYTES_PER_SAMPLE = Float32Array.BYTES_PER_ELEMENT;
const TRANSIENT_WINDOW = 960;
const MAX_TRUE_PEAK = -1;

function floats(bytes) {
  // FFmpeg emits little-endian floats. Copy into a naturally aligned buffer.
  const pcm = new Float32Array(bytes.length / BYTES_PER_SAMPLE);
  for (let i = 0; i < pcm.length; i++) pcm[i] = bytes.readFloatLE(i * BYTES_PER_SAMPLE);
  return pcm;
}

function decodeAudio(path, samples) {
  const pcm = execFileSync('ffmpeg', [
    '-nostdin', '-v', 'error', '-xerror', '-protocol_whitelist', 'file', '-i', path,
    '-map', '0:a:0', '-vn', '-ac', String(CHANNELS), '-ar', String(SAMPLE_RATE),
    '-af', `atrim=end_sample=${samples}`, '-f', 'f32le', 'pipe:1',
  ], { maxBuffer: samples * CHANNELS * BYTES_PER_SAMPLE + 65536 });
  return floats(pcm);
}

function samplePeak(pcm) {
  let index = 0;
  for (let i = 2; i < pcm.length; i += 2) {
    if (stereoMagnitude(pcm, i) > stereoMagnitude(pcm, index)) index = i;
  }
  return index / CHANNELS;
}

function stereoMagnitude(pcm, index) {
  return Math.max(Math.abs(pcm[index]), Math.abs(pcm[index + 1]));
}

export function prepareSound(timeline) {
  const samples = timeline.frames * SAMPLES_PER_FRAME;
  const recordings = new Map();
  const cues = [];
  const ids = new Set();
  const transientFrames = new Map();

  for (const [index, beat] of timeline.beats.entries()) {
    for (const [cueIndex, cue] of beat.cues.entries()) {
      if (cue.asset === undefined) continue;
      const label = `Beat ${index + 1} (${beat.title}) cue ${cueIndex + 1}`;
      if (typeof cue.id !== 'string' || !cue.id.trim() || ids.has(cue.id)) {
        throw new Error(`${label} sound cue needs a unique nonempty id`);
      }
      ids.add(cue.id);
      if (typeof cue.asset !== 'string' || !Object.hasOwn(timeline.assets, cue.asset)) {
        throw new Error(`${label} (${cue.id}) is missing audio asset ${JSON.stringify(cue.asset)}`);
      }
      if (!['bed', 'transient'].includes(cue.kind)) {
        throw new Error(`${label} (${cue.id}) sound kind must be bed or transient`);
      }
      const gainDb = cue.gainDb === undefined ? 0 : cue.gainDb;
      if (!Number.isFinite(gainDb) || gainDb < -60 || gainDb > 12) {
        throw new Error(`${label} (${cue.id}) gainDb must be between −60 and 12`);
      }

      const recording = timeline.assets[cue.asset];
      if (!recordings.has(recording)) {
        try {
          const pcm = decodeAudio(recording, samples);
          if (!pcm.length) throw new Error('Empty recording');
          recordings.set(recording, pcm);
        } catch {
          throw new Error(`${label} (${cue.id}) could not decode audio asset "${cue.asset}"`);
        }
      }
      const pcm = recordings.get(recording);
      const gain = 10 ** (gainDb / 20);
      let peakSample;
      if (cue.kind === 'transient') {
        const usedFrames = transientFrames.get(recording) ?? new Set();
        if (usedFrames.has(cue.frame)) {
          throw new Error(`${label} (${cue.id}) duplicates a transient from the same recording in frame ${cue.frame}`);
        }
        usedFrames.add(cue.frame);
        transientFrames.set(recording, usedFrames);
        peakSample = samplePeak(pcm);
        if (peakSample >= SAMPLES_PER_FRAME || !(stereoMagnitude(pcm, peakSample * CHANNELS) * gain > 0.0001)) {
          throw new Error(`${label} (${cue.id}) transient needs an audible peak in its first frame`);
        }
      }
      cues.push({ id: cue.id, frame: cue.frame, gain, pcm, peakSample });
    }
  }
  return cues;
}

export function mixSound(cues, startFrame, frameCount) {
  const mix = new Float32Array(frameCount * SAMPLES_PER_FRAME * CHANNELS);
  for (const { frame, pcm, gain } of cues) {
    const offset = (frame - startFrame) * SAMPLES_PER_FRAME * CHANNELS;
    const start = Math.max(0, -offset);
    const end = Math.min(pcm.length, mix.length - offset);
    for (let i = start; i < end; i++) mix[offset + i] += pcm[i] * gain;
  }
  const bytes = Buffer.alloc(mix.length * BYTES_PER_SAMPLE);
  for (let i = 0; i < mix.length; i++) bytes.writeFloatLE(mix[i], i * BYTES_PER_SAMPLE);
  return bytes;
}

function rise(pcm, index, channel) {
  const position = index * CHANNELS + channel;
  return pcm[position] - (index > 0 ? pcm[position - CHANNELS] : 0);
}

function transientMatch(mix, cue, expectedSample) {
  // Differencing attenuates sustained low-frequency music beneath a short cue.
  const sourceSamples = cue.pcm.length / CHANNELS;
  const templateStart = Math.max(0, cue.peakSample - 240);
  const templateLength = Math.min(
    TRANSIENT_WINDOW, sourceSamples - templateStart, mix.length / CHANNELS - expectedSample - templateStart,
  );
  if (templateLength <= 0) return null;
  const template = new Float32Array(templateLength * CHANNELS);
  let sourcePower = 0;
  for (let sample = 0; sample < templateLength; sample++) {
    for (let channel = 0; channel < CHANNELS; channel++) {
      const value = rise(cue.pcm, templateStart + sample, channel);
      template[sample * CHANNELS + channel] = value;
      sourcePower += value * value;
    }
  }

  const comparisonStart = expectedSample + templateStart;
  const available = mix.length / CHANNELS - templateLength;
  const first = Math.max(0, comparisonStart - SAMPLES_PER_FRAME);
  const last = Math.min(available, comparisonStart + SAMPLES_PER_FRAME);
  const expectedFrame = expectedSample / SAMPLES_PER_FRAME;
  let bestInFrame = { score: 0 };
  let bestNearby = { score: 0 };
  for (let candidate = first; candidate <= last; candidate++) {
    let cross = 0;
    let mixPower = 0;
    for (let sample = 0; sample < templateLength; sample++) {
      for (let channel = 0; channel < CHANNELS; channel++) {
        const value = rise(mix, candidate + sample, channel);
        cross += template[sample * CHANNELS + channel] * value;
        mixPower += value * value;
      }
    }
    const gain = cross / sourcePower;
    const score = cross / Math.sqrt(mixPower * sourcePower);
    if (gain < cue.gain * 0.15 || !(score >= 0.45)) continue;

    const peak = candidate - templateStart + cue.peakSample;
    if (Math.floor(peak / SAMPLES_PER_FRAME) === expectedFrame) {
      if (score > bestInFrame.score) bestInFrame = { peak, score };
    } else if (score > bestNearby.score) {
      bestNearby = { peak, score };
    }
  }
  return bestInFrame.peak ?? bestNearby.peak ?? null;
}

export function verifySound(path, cues, startFrame, frameCount) {
  const meter = spawnSync('ffmpeg', [
    '-nostdin', '-hide_banner', '-nostats', '-v', 'info', '-i', path,
    '-map', '0:a:0', '-af', 'ebur128=peak=true:framelog=verbose', '-f', 'null', '-',
  ], { encoding: 'utf8' });
  if (meter.error) throw meter.error;
  if (meter.status !== 0) throw new Error('Could not measure decoded audio levels');
  const summary = meter.stderr.slice(meter.stderr.lastIndexOf('Summary:'));
  const integrated = Number(summary.match(/I:\s*(-?[\d.]+)\s+LUFS/)?.[1]);
  const truePeak = Number(summary.match(/Peak:\s*(-inf|-?[\d.]+)\s+dBFS/)?.[1]?.replace('-inf', '-Infinity'));
  if (!Number.isFinite(integrated) || Number.isNaN(truePeak)) {
    throw new Error('Could not read integrated loudness and true peak');
  }
  if (truePeak > MAX_TRUE_PEAK) {
    throw new Error(`True peak ${truePeak} dBTP exceeds ${MAX_TRUE_PEAK} dBTP`);
  }

  const transients = cues.filter(cue => cue.peakSample !== undefined &&
    cue.frame >= startFrame && cue.frame < startFrame + frameCount);
  const measured = [];
  if (transients.length) {
    const mix = decodeAudio(path, frameCount * SAMPLES_PER_FRAME);
    for (const cue of transients) {
      const expected = cue.frame - startFrame;
      const sample = transientMatch(mix, cue, expected * SAMPLES_PER_FRAME);
      if (sample === null) throw new Error(`Transient "${cue.id}" is missing near frame ${expected}`);
      const actual = Math.floor(sample / SAMPLES_PER_FRAME);
      if (actual !== expected) {
        throw new Error(`Transient "${cue.id}" measured in frame ${actual}, expected frame ${expected}`);
      }
      measured.push({ id: cue.id, frame: actual, sample });
    }
  }

  return { integrated, truePeak, measured };
}
