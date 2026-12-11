#!/bin/bash
set -euo pipefail

cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

output="$work/From Brief to Video.mp4"
reported=$(./render examples/from-brief-to-video.json "$output")
[[ "$reported" == "$output" ]]
[[ "$(ffprobe -v error -show_entries stream=codec_type,width,height -of csv=p=0 "$output")" == video,1280,720 ]]
[[ "$(ffprobe -v error -show_entries format=duration -of csv=p=0 "$output")" == 10.000000 ]]
ffmpeg -nostdin -v error -xerror -i "$output" -f null -
