import { spawn, execFileSync } from 'node:child_process';
import { once } from 'node:events';
import { Readable } from 'node:stream';
import { pipeline } from 'node:stream/promises';
import { FPS } from './timeline.mjs';

export async function encode(staged, frames, images, audio) {
  const duration = String(frames / FPS);
  const ffmpeg = spawn('ffmpeg', [
    '-nostdin', '-v', 'error', '-xerror',
    '-f', 'image2pipe', '-framerate', String(FPS), '-c:v', 'mjpeg', '-i', 'pipe:0',
    '-f', 'f32le', '-ar', '48000', '-ac', '2', '-i', audio,
    '-map', '0:v:0', '-map', '1:a:0',
    '-vf', 'scale=in_range=full:out_range=tv:out_color_matrix=bt709,setsar=1',
    '-c:v', 'libx264', '-preset', 'veryfast', '-crf', '18', '-pix_fmt', 'yuv420p',
    '-color_primaries', 'bt709', '-color_trc', 'bt709', '-colorspace', 'bt709',
    '-c:a', 'aac', '-b:a', '192k', '-movie_timescale', '48000', '-movflags', '+faststart', '-t', duration, staged,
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

export function verify(path, profile, frames) {
  const { streams } = JSON.parse(execFileSync('ffprobe', [
    '-v', 'error', '-show_streams', '-of', 'json', path,
  ], { encoding: 'utf8' }));
  const [video, audio] = streams;
  if (streams.length !== 2 ||
      video.codec_name !== 'h264' ||
      video.width !== profile.width || video.height !== profile.height ||
      video.r_frame_rate !== `${FPS}/1` || Number(video.nb_frames) !== frames ||
      !Number.isFinite(Number(video.duration)) ||
      Math.abs(Number(video.duration) - frames / FPS) > 0.00001 ||
      audio.codec_name !== 'aac' || audio.sample_rate !== '48000' || audio.channels !== 2) {
    throw new Error('Encoded MP4 failed picture or sound format checks');
  }

  execFileSync('ffmpeg', [
    '-nostdin', '-v', 'error', '-xerror', '-i', path,
    '-map', '0:v:0', '-map', '0:a:0', '-f', 'null', '-',
  ]);
}
