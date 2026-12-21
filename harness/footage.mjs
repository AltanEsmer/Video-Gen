import { execFile } from 'node:child_process';
import { mkdir, readdir } from 'node:fs/promises';
import { join } from 'node:path';
import { promisify } from 'node:util';
import { beatLabel } from './files.mjs';
import { FPS } from './profiles.mjs';
import { firstFootageFrame } from './view/kit/footage.mjs';

const run = promisify(execFile);
const limit = { maxBuffer: 1 << 24 };

// Footage is decoded by FFmpeg, never played by the browser. The recording
// is conformed to 30 fps with the fps filter, and footage frame n is the n-th
// frame of that sequence. A beat that starts at film frame s shows footage
// frame first + f - s on film frame f (see view/kit/footage.mjs).

// The recordings that the beats' components play: for each, the beat, its
// label, the asset, the file and the footage frames from first to last that
// the whole beat shows.
export async function findFootage(timeline) {
  const found = [];
  for (const [index, beat] of timeline.beats.entries()) {
    if (!beat.component) continue;
    const { settings } = await import(new URL(`./view/kit/components/${beat.component.name}.mjs`, import.meta.url));
    for (const [name, kind] of Object.entries(settings)) {
      const asset = beat.component[name];
      if (!kind.footage || asset === undefined) continue;
      const first = firstFootageFrame(beat.component[kind.footage.start], FPS);
      found.push({
        index, beat, asset, path: timeline.assets[asset], first, last: first + beat.frameCount - 1,
        label: beatLabel(beat, index),
      });
    }
  }
  return found;
}

// The frames that decoding a recording at 30 fps produces. The count is what
// the fps filter delivers, which a duration times 30 can miss by one.
async function probe({ path, asset, label }) {
  try {
    const { stdout } = await run('ffprobe', [
      '-v', 'error', '-protocol_whitelist', 'file', '-select_streams', 'v:0',
      '-show_entries', 'stream=codec_type', '-of', 'json', path,
    ], limit);
    if (JSON.parse(stdout).streams?.[0]?.codec_type !== 'video') throw new Error('no picture');
    const { stdout: progress } = await run('ffmpeg', [
      '-nostdin', '-v', 'error', '-protocol_whitelist', 'file', '-i', path, '-an', '-sn',
      '-vf', `fps=${FPS}`, '-f', 'null', '-progress', 'pipe:1', '-nostats', '-',
    ], limit);
    const count = Number([...progress.matchAll(/^frame=(\d+)$/gm)].pop()?.[1]);
    if (!(count > 0)) throw new Error('no picture');
    return count;
  } catch {
    throw new Error(`${label} footage "${asset}" cannot be decoded`);
  }
}

// Rejects, before anything is drawn, footage that cannot be decoded or that
// is shorter than its beat needs, naming the beat.
export async function checkFootage(timeline) {
  const footage = await findFootage(timeline);
  for (const use of footage) {
    const frames = await probe(use);
    if (use.last >= frames) {
      throw new Error(`${use.label} footage "${use.asset}" is too short: the beat needs footage frames ${use.first} to ${use.last} at ${FPS} fps and the recording has ${frames}`);
    }
  }
  return footage;
}

// The footage frames that drawing a range of film frames asks for. A frame
// asks for its own footage frame and, in a beat that is brought in by a
// transition, for the last frame of the beat before it. The first film frame
// is drawn when the page opens.
function wanted({ beat, index, first }, timeline, ranges) {
  const end = beat.startFrame + beat.frameCount - 1;
  const frames = [];
  for (const [from, to] of ranges) {
    if (from <= end && to >= beat.startFrame) {
      frames.push(first + Math.max(from, beat.startFrame) - beat.startFrame, first + Math.min(to, end) - beat.startFrame);
    }
  }
  const next = timeline.beats[index + 1];
  const nextEnd = next && next.startFrame + next.frameCount - 1;
  if (next?.transition && ranges.some(([from, to]) => from <= nextEnd && to >= next.startFrame)) {
    frames.push(first + beat.frameCount - 1);
  }
  return frames;
}

// Decodes what drawing the film frame ranges needs into the directory, one
// folder per beat named by its first film frame. Decoding stops with an
// error that names the beat when the recording cannot be decoded or ends too
// soon. The footage is decoded again on every render, so there is no cache
// to invalidate, and the directory belongs to the render's staging area.
export async function decodeFootage(timeline, footage, directory, ranges) {
  for (const use of footage) {
    const frames = wanted(use, timeline, ranges);
    if (frames.length === 0) continue;
    const from = Math.min(...frames);
    const to = Math.max(...frames);
    const folder = join(directory, String(use.beat.startFrame));
    await mkdir(folder, { recursive: true });
    try {
      await run('ffmpeg', [
        '-nostdin', '-v', 'error', '-xerror', '-protocol_whitelist', 'file', '-i', use.path,
        '-an', '-sn', '-vf', `fps=${FPS},select='between(n\\,${from}\\,${to})'`,
        '-fps_mode', 'passthrough', '-frames:v', String(to - from + 1),
        '-compression_level', '1', '-start_number', String(from), join(folder, '%d.png'),
      ], limit);
    } catch {
      throw new Error(`${use.label} footage "${use.asset}" cannot be decoded`);
    }
    const count = (await readdir(folder)).length;
    if (count < to - from + 1) {
      throw new Error(`${use.label} footage "${use.asset}" is too short: the beat needs footage frame ${to} at ${FPS} fps and the recording ends at frame ${from + count - 1}`);
    }
  }
}
