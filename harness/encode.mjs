import { spawn } from 'node:child_process';
import { once } from 'node:events';
import { Readable } from 'node:stream';
import { pipeline } from 'node:stream/promises';
import { FPS } from './profiles.mjs';

export async function encode(staged, frames, images, audio) {
  const duration = String(frames / FPS);
  const ffmpeg = spawn('ffmpeg', [
    '-nostdin', '-v', 'error', '-xerror',
    '-f', 'image2pipe', '-framerate', String(FPS), '-c:v', 'mjpeg', '-i', 'pipe:0',
    '-f', 'f32le', '-ar', '48000', '-ac', '2', '-i', audio,
    '-map', '0:v:0', '-map', '1:a:0',
    '-vf', 'scale=in_range=full:out_range=tv:out_color_matrix=bt709,setsar=1,sidedata=mode=delete:type=ICC_PROFILE,setparams=range=limited:color_primaries=bt709:color_trc=bt709:colorspace=bt709',
    '-c:v', 'libx264', '-preset', 'veryfast', '-crf', '18', '-pix_fmt', 'yuv420p',
    '-color_primaries', 'bt709', '-color_trc', 'bt709', '-colorspace', 'bt709',
    '-c:a', 'aac', '-b:a', '192k', '-movie_timescale', '48000', '-movflags', '+faststart+write_colr', '-t', duration, staged,
  ], { stdio: ['pipe', 'ignore', 'inherit'] });

  const closed = once(ffmpeg, 'close');
  try {
    const [[code]] = await Promise.all([
      closed,
      pipeline(Readable.from(images), ffmpeg.stdin),
    ]);
    if (code !== 0) throw new Error(`FFmpeg exited with status ${code}`);
  } catch (error) {
    if (ffmpeg.exitCode === null) ffmpeg.kill();
    await closed.catch(() => {});
    throw error;
  }
}
