import { link, lstat, mkdtemp, rm, stat, writeFile } from 'node:fs/promises';
import { dirname, extname, join, resolve } from 'node:path';
import { parseArgs } from 'node:util';
import { captureFrame, openFilm } from './browser.mjs';
import { encode, verify } from './encode.mjs';
import { mixSound, prepareSound, verifySound } from './sound.mjs';
import { FPS, readTimeline } from './timeline.mjs';

export const profiles = new Map([
  ['preview', { width: 720, height: 1280 }],
]);

async function assertFresh(output) {
  const directory = dirname(output);
  if (!(await stat(directory).catch(() => null))?.isDirectory()) {
    throw new Error(`Output directory does not exist: ${directory}`);
  }
  try {
    await lstat(output);
  } catch (error) {
    if (error.code === 'ENOENT') return;
    throw error;
  }
  throw new Error(`Output already exists: ${output}`);
}

function getFrameRange(timeline, beatNumber) {
  if (beatNumber === undefined) return { startFrame: 0, frameCount: timeline.frames };
  const index = Number(beatNumber) - 1;
  if (!Number.isInteger(index) || !timeline.beats[index]) throw new Error('Beat number is out of range');
  return timeline.beats[index];
}

async function* getImages(page, startFrame, frameCount) {
  for (let frame = startFrame; frame < startFrame + frameCount; frame++) {
    yield await captureFrame(page, frame, 'jpeg');
  }
}

export async function main(args) {
  const { values, positionals } = parseArgs({
    args,
    allowPositionals: true,
    options: {
      beat: { type: 'string' },
      still: { type: 'string' },
      live: { type: 'boolean' },
    },
  });
  if (positionals.length !== (values.live ? 2 : 3) || (values.live && (values.still || values.beat))) {
    throw new Error('Usage: render-film TIMELINE PROFILE OUTPUT [--beat N] [--still SECONDS], or render-film TIMELINE PROFILE --live');
  }

  const [input, profileName, destination] = positionals;
  const profile = profiles.get(profileName);
  if (!profile) throw new Error(`Unknown profile: ${profileName}`);
  const { timeline, cues } = prepareSound(await readTimeline(input));
  const { startFrame, frameCount } = getFrameRange(timeline, values.beat);
  const isStill = values.still !== undefined;

  let framePosition;
  if (isStill) {
    framePosition = Number(values.still) * FPS;
    if (!values.still.trim() || !Number.isFinite(framePosition) || framePosition < 0 || framePosition >= frameCount) {
      throw new Error('Still time must be within the selected frame range');
    }
    framePosition += startFrame;
  }

  if (values.live) {
    const { browser, page } = await openFilm(timeline, profile, true);
    try {
      await page.waitForEvent('close', { timeout: 0 });
    } finally {
      await browser.close();
    }
    return;
  }

  const output = resolve(destination);
  const extension = isStill ? '.png' : '.mp4';
  if (extname(output).toLowerCase() !== extension) throw new Error(`Output must be an ${extension} file`);
  await assertFresh(output);
  const staging = await mkdtemp(join(dirname(output), '.video-gen-'));
  const staged = join(staging, `output${extension}`);
  try {
    const { browser, page } = await openFilm(timeline, profile);
    try {
      if (isStill) {
        await writeFile(staged, await captureFrame(page, framePosition, 'png'));
      } else {
        const audio = join(staging, 'sound.f32');
        await writeFile(audio, mixSound(cues, startFrame, frameCount));
        await encode(staged, frameCount, getImages(page, startFrame, frameCount), audio);
        verify(staged, profile, frameCount);
        verifySound(staged, cues, startFrame, frameCount);
      }
    } finally {
      await browser.close();
    }
    try {
      await link(staged, output);
    } catch (error) {
      if (error.code === 'EEXIST') throw new Error(`Output already exists: ${output}`);
      throw error;
    }
  } finally {
    await rm(staging, { recursive: true, force: true });
  }
  console.log(output);
}
