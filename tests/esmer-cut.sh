#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
for version in v1 v2; do
    movie="$work/$version.mp4"
    ./render-film "films/esmer-market/cut-$version.json" preview "$movie" --beat 1
    ffmpeg -v error -xerror -i "$movie" -vf scale=72:128 -pix_fmt gray -f rawvideo "$work/$version.gray" \
        -map 0:a -f s16le "$work/$version.pcm"
done
python3 - "$work" <<'PY'
from array import array
from pathlib import Path
import sys

work = Path(sys.argv[1])
def opening(version, switch):
    pixels = (work / f'{version}.gray').read_bytes()
    size = 72 * 128
    assert len(pixels) == size * 105
    light = [sum(pixels[i:i+size]) / size for i in range(0,len(pixels),size)]
    # The sign must begin brightening on the switch frame, even before spill.
    def sign(frame):
        start = frame * size
        return sum(pixels[start+32*72:start+80*72]) / (48 * 72)
    assert sign(switch) > sign(switch-1) + 1, f'{version} sign still dark at frame {switch}'
    samples = array('h', (work / f'{version}.pcm').read_bytes())
    # Stereo bed after the switch, with energy on both sides.
    tail = samples[2*48000*2:3*48000*2]
    assert sum(abs(l-r) for l,r in zip(tail[::2],tail[1::2])) / 48000 > 100
    return light, samples

original, a = opening('v1', 15)
early, b = opening('v2', 12)
assert early[14] > original[14] + 1, 'Sign did not light earlier'
assert abs(original[30]-early[30]) < 0.5, 'Spill changed'
# Each switch should be audible against the identical music bed.
def difference(frame):
    start = frame * 3200
    return max(abs(x-y) for x,y in zip(a[start:start+1600], b[start:start+1600]))
assert difference(10) < 500 and min(difference(12), difference(15)) > 2500
PY
