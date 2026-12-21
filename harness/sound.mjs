import { execFileSync, spawnSync } from 'node:child_process';
import { assertLoudness } from './loudness.mjs';
import { FPS } from './profiles.mjs';

export const SAMPLE_RATE = 48000;
const CHANNELS = 2;
const SAMPLES_PER_FRAME = SAMPLE_RATE / FPS;
const BYTES_PER_SAMPLE = Float32Array.BYTES_PER_ELEMENT;
const TRANSIENT_WINDOW = 960;
const ONSET_TOLERANCE = 48;
const MAX_TRUE_PEAK = -1;
const AUTOMATIC_FADE_OUT = 0.2 * SAMPLE_RATE;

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

function fadeSamples(cue, setting, label) {
  const seconds = cue[setting];
  if (!Number.isFinite(seconds) || seconds < 0) {
    throw new Error(`${label} (${cue.id}) ${setting} must be zero or a positive number of seconds`);
  }
  return Math.round(seconds * SAMPLE_RATE);
}

// The fades of a bed, in samples from the start of its recording. A bed plays
// until its recording or the cut ends, and its fade-out finishes there. A bed
// that the end of the cut interrupts fades out briefly unless it states a time.
function bedFades(cue, label, length, interrupted) {
  const fadeIn = cue.fadeIn === undefined ? 0 : fadeSamples(cue, 'fadeIn', label);
  let fadeOut = interrupted ? Math.min(AUTOMATIC_FADE_OUT, Math.max(0, length - fadeIn)) : 0;
  if (cue.fadeOut !== undefined) fadeOut = fadeSamples(cue, 'fadeOut', label);
  if (fadeIn + fadeOut > length) {
    throw new Error(`${label} (${cue.id}) fades take ${(fadeIn + fadeOut) / SAMPLE_RATE} s and the bed plays for only ${length / SAMPLE_RATE} s`);
  }
  return fadeIn || fadeOut ? { fadeIn, fadeOut, length } : undefined;
}

// A raised cosine, so a fade starts and ends without a corner in the level.
function fadeLevel({ fadeIn, fadeOut, length }, sample) {
  let progress = 1;
  if (sample < fadeIn) progress = sample / fadeIn;
  else if (sample >= length - fadeOut) progress = (length - sample) / fadeOut;
  return 0.5 - 0.5 * Math.cos(Math.PI * progress);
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
          // One sample past the cut shows whether the recording runs on beyond it.
          const decoded = decodeAudio(recording, samples + 1);
          if (!decoded.length) throw new Error('Empty recording');
          const pcm = decoded.subarray(0, samples * CHANNELS);
          recordings.set(recording, { pcm, runsOn: decoded.length > pcm.length });
        } catch {
          throw new Error(`${label} (${cue.id}) could not decode audio asset "${cue.asset}"`);
        }
      }
      const { pcm, runsOn } = recordings.get(recording);
      const gain = 10 ** (gainDb / 20);
      let peakSample;
      let fades;
      if (cue.kind === 'bed') {
        const remaining = samples - cue.frame * SAMPLES_PER_FRAME;
        const length = Math.min(pcm.length / CHANNELS, remaining);
        fades = bedFades(cue, label, length, runsOn || pcm.length / CHANNELS > remaining);
      }
      if (cue.kind === 'transient') {
        const fade = ['fadeIn', 'fadeOut'].find(setting => cue[setting] !== undefined);
        if (fade) throw new Error(`${label} (${cue.id}) ${fade} applies to bed cues only`);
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
      cues.push({ id: cue.id, frame: cue.frame, gain, pcm, peakSample, fades });
    }
  }
  return cues;
}

function mixPcm(cues, startFrame, frameCount) {
  const mix = new Float32Array(frameCount * SAMPLES_PER_FRAME * CHANNELS);
  for (const { frame, pcm, gain, fades } of cues) {
    const offset = (frame - startFrame) * SAMPLES_PER_FRAME * CHANNELS;
    const start = Math.max(0, -offset);
    const end = Math.min(pcm.length, mix.length - offset);
    if (fades) {
      for (let i = start; i < end; i++) {
        mix[offset + i] += pcm[i] * gain * fadeLevel(fades, Math.floor(i / CHANNELS));
      }
    } else {
      for (let i = start; i < end; i++) mix[offset + i] += pcm[i] * gain;
    }
  }
  return mix;
}

export function mixSound(cues, startFrame, frameCount) {
  const mix = mixPcm(cues, startFrame, frameCount);
  const bytes = Buffer.alloc(mix.length * BYTES_PER_SAMPLE);
  for (let i = 0; i < mix.length; i++) bytes.writeFloatLE(mix[i], i * BYTES_PER_SAMPLE);
  return bytes;
}

function rise(pcm, index, channel) {
  const position = index * CHANNELS + channel;
  return pcm[position] - (index > 0 ? pcm[position - CHANNELS] : 0);
}

function transientTemplate(cue, expectedSample, totalSamples) {
  const offset = Math.max(0, cue.peakSample - 240);
  const length = Math.min(TRANSIENT_WINDOW, cue.pcm.length / CHANNELS - offset, totalSamples - expectedSample - offset);
  const waveform = new Float32Array(Math.max(0, length) * CHANNELS);
  let power = 0;
  for (let sample = 0; sample < length; sample++) {
    for (let channel = 0; channel < CHANNELS; channel++) {
      const value = rise(cue.pcm, offset + sample, channel);
      waveform[sample * CHANNELS + channel] = value;
      power += value * value;
    }
  }
  return { offset, length, waveform, power };
}

function correlate(pcm, start, template) {
  let cross = 0;
  let power = 0;
  for (let sample = 0; sample < template.length; sample++) {
    for (let channel = 0; channel < CHANNELS; channel++) {
      const value = rise(pcm, start + sample, channel);
      cross += template.waveform[sample * CHANNELS + channel] * value;
      power += value * value;
    }
  }
  return {
    gain: cross / template.power,
    score: cross / Math.sqrt(power * template.power),
  };
}

function strongestMatch(pcm, comparisonStart, template, radius, accept) {
  const first = Math.max(0, comparisonStart - radius);
  const last = Math.min(pcm.length / CHANNELS - template.length, comparisonStart + radius);
  let best = null;
  for (let sample = first; sample <= last; sample++) {
    const { gain, score } = correlate(pcm, sample, template);
    if (accept(gain, score) && (!best || score > best.score)) best = { sample, score };
  }
  return best?.sample ?? null;
}

function quietBeforeOnset(residual, expectedSample, template, gain) {
  // Leave room for AAC pre-echo immediately before the scheduled sample.
  const end = Math.max(0, expectedSample - ONSET_TOLERANCE);
  const start = Math.max(0, end - TRANSIENT_WINDOW / 2);
  if (start === end) return true;
  let power = 0;
  for (let sample = start; sample < end; sample++) {
    for (let channel = 0; channel < CHANNELS; channel++) {
      power += rise(residual, sample, channel) ** 2;
    }
  }
  const cuePower = template.power * gain ** 2 / template.length;
  return power / (end - start) < cuePower * 0.45;
}

function measuredOnset(decoded, residual, cue, expectedSample) {
  const template = transientTemplate(cue, expectedSample, decoded.length / CHANNELS);
  const comparisonStart = expectedSample + template.offset;
  if (template.power === 0) return { accepted: null, nearby: null };

  // Remove the other scheduled sounds, leaving only this cue and codec error.
  const isolated = residual.slice();
  const cueLength = Math.min(cue.pcm.length, isolated.length - expectedSample * CHANNELS);
  for (let index = 0; index < cueLength; index++) {
    isolated[expectedSample * CHANNELS + index] += cue.pcm[index] * cue.gain;
  }

  // The muxed PCM and decoded AAC share a sample clock. Allow a small
  // correlation search for codec variation while rejecting periodic tails.
  const matched = strongestMatch(isolated, comparisonStart, template, ONSET_TOLERANCE,
    (gain, score) => gain >= cue.gain * 0.7 && gain <= cue.gain * 1.4 && score >= 0.45);
  if (matched !== null && quietBeforeOnset(residual, expectedSample, template, cue.gain)) {
    return { accepted: matched - template.offset + cue.peakSample, nearby: null };
  }

  // Use a wider search only to report which frame an audible cue fell in.
  const nearby = strongestMatch(decoded, comparisonStart, template, SAMPLES_PER_FRAME,
    (gain, score) => gain >= cue.gain * 0.15 && score >= 0.45);
  return { accepted: null, nearby: nearby === null ? null : nearby - template.offset + cue.peakSample };
}

// A loudness target applies to a full cut, so pass none for a selected beat.
export function verifySound(path, cues, startFrame, frameCount, loudness) {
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
  if (loudness) assertLoudness(integrated, loudness);

  const transients = cues.filter(cue => cue.peakSample !== undefined &&
    cue.frame >= startFrame && cue.frame < startFrame + frameCount);
  const measured = [];
  if (transients.length) {
    const decoded = decodeAudio(path, frameCount * SAMPLES_PER_FRAME);
    const expectedMix = mixPcm(cues, startFrame, frameCount);
    const residual = decoded.map((sample, index) => sample - expectedMix[index]);
    for (const cue of transients) {
      const expected = cue.frame - startFrame;
      const { accepted, nearby } = measuredOnset(decoded, residual, cue, expected * SAMPLES_PER_FRAME);
      const sample = accepted ?? nearby;
      const actual = Math.floor(sample / SAMPLES_PER_FRAME);
      if (sample !== null && actual !== expected) {
        throw new Error(`Transient "${cue.id}" measured in frame ${actual}, expected frame ${expected}`);
      }
      if (accepted === null) {
        throw new Error(`Transient "${cue.id}" is missing or does not match the scheduled onset in frame ${expected}`);
      }
      measured.push({ id: cue.id, frame: actual, sample });
    }
  }

  return { integrated, truePeak, measured };
}
