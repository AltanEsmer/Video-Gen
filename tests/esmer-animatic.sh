#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
movie="$work/lantern.mp4"
[[ "$(./render-film films/esmer-market/animatic-v1.json preview "$movie")" == "$movie" ]]
ffmpeg -v error -xerror -i "$movie" -vf scale=72:128 -pix_fmt gray -f rawvideo "$work/frames"
# The left shelf post used to cover the first m in Çemberden.
ffmpeg -v error -xerror -ss 11 -i "$movie" -vf crop=12:70:104:922 -frames:v 1 -pix_fmt gray -f rawvideo "$work/letter"
ffmpeg -v error -xerror -i "$movie" -ac 1 -f s16le "$work/guide"
python3 - "$work" <<'PY'
from array import array
from pathlib import Path
import sys

work = Path(sys.argv[1])
assert sum(p > 180 for p in (work / 'letter').read_bytes()) > 60, 'Shelf obscures the location'
pixels = (work / 'frames').read_bytes()
size = 72 * 128
frames = [pixels[i:i+size] for i in range(0, len(pixels), size)]
assert 360 <= len(frames) <= 450
assert max(array('h', (work / 'guide').read_bytes())) > 1000, 'Silent guide'

def difference(a, b):
    return sum(abs(x-y) for x, y in zip(a, b)) / size

assert sum(frames[45]) > 1.15 * sum(frames[0]), 'Sign never lights'
assert difference(frames[45], frames[180]) > 15, 'Missing aisle reveal'
assert max(difference(a, b) for a, b in zip(frames, frames[1:])) < 18, 'Abrupt cut'
assert max(difference(f, frames[-1]) for f in frames[-75:]) < 1, 'Closing hold moves'
PY
