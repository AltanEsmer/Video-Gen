#!/bin/bash
set -euo pipefail

cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
fixture=films/motion-study

original="$work/original.mp4"
revision="$work/revision.mp4"
[[ "$(./render-film "$fixture/original.json" preview "$original")" == "$original" ]]
shasum "$original" > "$work/original.sha"
[[ "$(./render-film "$fixture/revision.json" preview "$revision")" == "$revision" ]]
shasum -c "$work/original.sha"

for cut in "$original" "$revision"; do
    [[ "$(ffprobe -v error -select_streams v:0 -show_entries stream=duration,nb_frames -of csv=p=0 "$cut")" == 7.000000,210 ]]
    ffmpeg -nostdin -v error -xerror -i "$cut" -vf "select='eq(n,119)+eq(n,120)+eq(n,149)+eq(n,150)',crop=32:32:0:0,scale=1:1,format=rgb24" \
        -fps_mode passthrough -an -f rawvideo "$cut.rgb"
done

# Read a corner of each decoded frame. Terracotta identifies Settle and green identifies Follow.
node --input-type=module - "$original.rgb" "$revision.rgb" <<'JS'
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';

function colors(path) {
  const pixels = readFileSync(path);
  assert.equal(pixels.length, 12);
  return [0, 3, 6, 9].map(offset => {
    const [red, green, blue] = pixels.subarray(offset, offset + 3);
    if (red > green + 25 && red > blue + 25) return 'terracotta';
    if (green > red + 25 && green > blue + 25) return 'green';
    return 'unexpected';
  });
}

assert.deepEqual(colors(process.argv[2]), ['terracotta', 'terracotta', 'terracotta', 'green']);
assert.deepEqual(colors(process.argv[3]), ['terracotta', 'green', 'green', 'green']);
JS
