import { execFileSync } from 'node:child_process';
import { FPS } from './timeline.mjs';

function durationMatches(stream, samples, rate) {
  const [numerator, denominator] = (stream.time_base ?? '').split('/').map(Number);
  return Number(stream.start_pts) === 0 &&
    Number(stream.duration_ts) * numerator * rate === samples * denominator;
}

function verifyFrameClock(path, timeBase, frameCount) {
  const { frames } = JSON.parse(execFileSync('ffprobe', [
    '-v', 'error', '-err_detect', 'explode', '-select_streams', 'v:0',
    '-show_frames', '-show_entries', 'frame=pts', '-of', 'json', path,
  ], { encoding: 'utf8' }));
  if (frames.length !== frameCount) {
    throw new Error(`Expected to decode ${frameCount} picture frames, got ${frames.length}`);
  }
  const [numerator, denominator] = timeBase.split('/').map(Number);
  const ticksPerFrame = denominator / (numerator * FPS);
  for (const [index, frame] of frames.entries()) {
    const expected = Math.round(index * ticksPerFrame);
    if (frame.pts !== expected) {
      throw new Error(`Picture frame ${index} has presentation timestamp ${frame.pts}, expected ${expected} ticks`);
    }
  }
}

export function verify(path, profile, frames) {
  const { streams, format } = JSON.parse(execFileSync('ffprobe', [
    '-v', 'error', '-show_streams', '-show_format', '-of', 'json', path,
  ], { encoding: 'utf8' }));
  const video = streams.find(stream => stream.codec_type === 'video');
  const audio = streams.find(stream => stream.codec_type === 'audio');
  const brand = format.tags?.major_brand?.trim();

  if (streams.length !== 2 || !video || !audio ||
      !format.format_name.split(',').includes('mp4') || !brand || /^(qt|3g[2p])/i.test(brand)) {
    throw new Error('Expected an MP4 with one video stream and one stereo audio stream');
  }
  if (video.side_data_list?.some(data => data.side_data_type === 'Display Matrix')) {
    throw new Error('Expected portrait picture without a display transform');
  }
  if (video.width !== profile.width || video.height !== profile.height) {
    throw new Error(`Expected ${profile.width} × ${profile.height} ${profile.name} picture, got ${video.width} × ${video.height}`);
  }
  if (video.codec_name !== 'h264' || video.pix_fmt !== 'yuv420p' ||
      video.color_range !== 'tv' || video.color_space !== 'bt709' ||
      video.color_transfer !== 'bt709' || video.color_primaries !== 'bt709' ||
      video.sample_aspect_ratio !== '1:1' || video.field_order !== 'progressive') {
    throw new Error('Expected progressive square-pixel SDR BT.709 H.264 picture');
  }
  if (video.r_frame_rate !== `${FPS}/1` || video.avg_frame_rate !== `${FPS}/1` ||
      Number(video.nb_frames) !== frames || !durationMatches(video, frames, FPS)) {
    throw new Error(`Expected ${frames} video frames at ${FPS} fps starting at zero`);
  }
  if (audio.codec_name !== 'aac' || audio.sample_rate !== '48000' ||
      audio.channels !== 2 || audio.channel_layout !== 'stereo' ||
      !durationMatches(audio, frames * (48000 / FPS), 48000)) {
    throw new Error('Expected 48 kHz stereo AAC starting at zero and matching picture duration');
  }

  verifyFrameClock(path, video.time_base, frames);

  const progress = execFileSync('ffmpeg', [
    '-nostdin', '-v', 'error', '-xerror', '-err_detect', 'explode', '-i', path,
    '-map', '0:v:0', '-map', '0:a:0', '-fps_mode', 'passthrough',
    '-progress', 'pipe:1', '-f', 'null', '-',
  ], { encoding: 'utf8' });
  const decodedFrames = [...progress.matchAll(/^frame=(\d+)$/gm)].at(-1)?.[1];
  if (Number(decodedFrames) !== frames) {
    throw new Error(`Expected to decode ${frames} video frames, decoded ${decodedFrames ?? 'none'}`);
  }
}
