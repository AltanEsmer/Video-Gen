#!/bin/bash
set -euo pipefail

cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

for seconds in 1 2; do
    printf '{"beats":[{"title":"Write","duration":%s,"motion":"write"}]}\n' "$seconds" > "$work/beat.json"
    output="$work/cut $seconds.mp4"
    [[ "$(./render "$work/beat.json" "$output")" == "$output" ]]
    [[ "$(ffprobe -v error -show_entries stream=codec_type,width,height -of csv=p=0 "$output")" == video,1280,720 ]]
    [[ "$(ffprobe -v error -show_entries format=duration -of csv=p=0 "$output")" == "$seconds.000000" ]]
    ffmpeg -nostdin -v error -xerror -i "$output" -f null -
done
