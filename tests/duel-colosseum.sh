#!/bin/bash
set -euo pipefail

cd "$(dirname "$0")/.."
blender=${BLENDER_BIN:-/Applications/Blender.app/Contents/MacOS/Blender}
out=$(mktemp -d)
trap 'rm -rf "$out"' EXIT
"$blender" --background --factory-startup --python-exit-code 1 \
    --python concepts/duel/preview_colosseum.py -- "$out" smoke
[[ "$(ffprobe -v error -select_streams v -show_entries stream=width,height -of csv=p=0 "$out/arena-0076.png")" == 480,270 ]]
[[ -s "$out/colosseum.blend" ]]
