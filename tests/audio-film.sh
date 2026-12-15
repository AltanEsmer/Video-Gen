#!/bin/bash
set -euo pipefail

cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
fixture=films/motion-study

original="$work/original.mp4"
revision="$work/revision.mp4"
[[ "$(./render-film "$fixture/audio-original.json" preview "$original")" == "$original" ]]
shasum "$original" > "$work/original.sha"
[[ "$(./render-film "$fixture/audio-revision.json" preview "$revision")" == "$revision" ]]
shasum -c "$work/original.sha"

for cut in "$original" "$revision"; do
    [[ "$(ffprobe -v error -select_streams v:0 -show_entries stream=start_time,duration,nb_frames -of csv=p=0 "$cut")" == 0.000000,2.000000,60 ]]
    [[ "$(ffprobe -v error -select_streams a:0 -show_entries stream=codec_name,sample_rate,channels,start_time,duration -of csv=p=0 "$cut")" == aac,48000,2,0.000000,2.000000 ]]
    ffmpeg -nostdin -v error -xerror -i "$cut" -vf "select='eq(n,17)+eq(n,18)+eq(n,32)+eq(n,33)',crop=32:32:0:0,scale=1:1,format=rgb24" \
        -fps_mode passthrough -an -f rawvideo "$cut.rgb"
    ffmpeg -nostdin -v error -xerror -i "$cut" -map 0:a:0 -ac 1 -af 'highpass=f=800' -f f32le "$cut.pcm"
done

node --input-type=module - "$original" "$revision" <<'JS'
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';

function colors(path) {
  const pixels = readFileSync(path + '.rgb');
  assert.equal(pixels.length, 12);
  return [0, 3, 6, 9].map(offset => {
    const [red, green, blue] = pixels.subarray(offset, offset + 3);
    return red > blue + 90 && green > blue + 70;
  });
}

function peakFrame(path) {
  const pcm = readFileSync(path + '.pcm');
  let peak = 0;
  let frame = -1;
  for (let i = 0; i < 96000; i++) {
    const magnitude = Math.abs(pcm.readFloatLE(i * 4));
    if (magnitude > peak) {
      peak = magnitude;
      frame = Math.floor(i / 1600);
    }
  }
  assert.ok(peak > 0.15, 'Expected a clear tap in the decoded mix');
  return frame;
}

const [original, revision] = process.argv.slice(2);
assert.deepEqual(colors(original), [false, true, true, true]);
assert.deepEqual(colors(revision), [false, false, false, true]);
assert.equal(peakFrame(original), 18);
assert.equal(peakFrame(revision), 33);
JS
