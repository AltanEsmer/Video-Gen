import { rmSync } from 'node:fs';
import { lstat, mkdtemp, rm, stat, writeFile } from 'node:fs/promises';
import { constants, tmpdir } from 'node:os';
import { dirname, extname, join, resolve } from 'node:path';
import { parseArgs } from 'node:util';
import { captureFrame, openFilm } from './browser.mjs';
import { encode } from './encode.mjs';
import { checkFootage, decodeFootage } from './footage.mjs';
import { getPicture } from './formats.mjs';
import { publishFresh } from './output.mjs';
import { getProfile } from './profiles.mjs';
import { verify } from './verify.mjs';
import { mixSound, prepareSound, verifySound } from './sound.mjs';
import { FPS, getFrameRange, readTimeline } from './timeline.mjs';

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

// Removes the staging area when the command is stopped with SIGINT or
// SIGTERM, which skips the finally blocks. Returns the function that ends it.
function removeOnSignal(directory) {
  const handlers = ['SIGINT', 'SIGTERM'].map(signal => {
    const handler = () => {
      rmSync(directory, { recursive: true, force: true, maxRetries: 5, retryDelay: 50 });
      process.exit(128 + constants.signals[signal]);
    };
    process.on(signal, handler);
    return [signal, handler];
  });
  return () => handlers.forEach(([signal, handler]) => process.off(signal, handler));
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
      guides: { type: 'boolean' },
      format: { type: 'string' },
    },
  });
  if (positionals.length !== (values.live ? 2 : 3) || (values.live && (values.still || values.beat))) {
    throw new Error('Usage: render-film TIMELINE PROFILE OUTPUT [--format FORMAT] [--beat N] [--still SECONDS [--guides]], or render-film TIMELINE PROFILE [--format FORMAT] --live');
  }
  if (values.guides && values.still === undefined) {
    throw new Error('Safe-area guides are drawn on stills only. Use --guides with --still');
  }

  const [input, profileName, destination] = positionals;
  const profile = getProfile(profileName);
  const timeline = await readTimeline(input, profile);
  const picture = getPicture(profile, timeline, values.format);
  const cues = prepareSound(timeline);
  const footage = await checkFootage(timeline);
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

  // The film frames that drawing asks for. The first frame is drawn when
  // the page opens, and live mode can seek anywhere.
  const ranges = values.live ? [[0, timeline.frames - 1]]
    : isStill ? [[0, 0], [Math.floor(framePosition), Math.floor(framePosition)]]
      : [[0, 0], [startFrame, startFrame + frameCount - 1]];

  if (values.live) {
    const staging = await mkdtemp(join(tmpdir(), '.video-gen-'));
    const stopRemoving = removeOnSignal(staging);
    try {
      await decodeFootage(timeline, footage, join(staging, 'footage'), ranges);
      const { browser, page } = await openFilm(timeline, picture, true, join(staging, 'footage'));
      try {
        await page.waitForEvent('close', { timeout: 0 });
      } finally {
        await browser.close();
      }
    } finally {
      stopRemoving();
      await rm(staging, { recursive: true, force: true });
    }
    return;
  }

  const output = resolve(destination);
  const extension = isStill ? '.png' : '.mp4';
  if (extname(output).toLowerCase() !== extension) throw new Error(`Output must be an ${extension} file`);
  await assertFresh(output);
  const staging = await mkdtemp(join(dirname(output), '.video-gen-'));
  const staged = join(staging, `output${extension}`);
  const stopRemoving = removeOnSignal(staging);
  try {
    // Decoded footage frames live in the staging area, which is removed when
    // the command ends, whatever its outcome.
    await decodeFootage(timeline, footage, join(staging, 'footage'), ranges);
    const { browser, page } = await openFilm(timeline, picture, false, join(staging, 'footage'));
    try {
      if (isStill) {
        await writeFile(staged, await captureFrame(page, framePosition, 'png', values.guides));
      } else {
        const audio = join(staging, 'sound.f32');
        await writeFile(audio, mixSound(cues, startFrame, frameCount));
        await encode(staged, frameCount, getImages(page, startFrame, frameCount), audio);
        verify(staged, picture, frameCount);
        verifySound(staged, cues, startFrame, frameCount, values.beat === undefined ? timeline.loudness : undefined);
      }
    } finally {
      await browser.close();
    }
    await publishFresh(staged, output);
  } finally {
    stopRemoving();
    await rm(staging, { recursive: true, force: true });
  }
  console.log(output);
}
