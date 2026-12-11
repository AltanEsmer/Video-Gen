#!/bin/bash
set -euo pipefail

cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

render=concepts/final-lap/render
timeline=concepts/final-lap/animatic.json
output="$work/corner study.mp4"

[[ "$("$render" "$timeline" corner "$output")" == "$output" ]]
picture=$(ffprobe -v error -select_streams v \
    -show_entries stream=codec_name,width,height,r_frame_rate,duration,nb_frames \
    -of csv=p=0 "$output")
[[ "$picture" == h264,1280,720,60/1,5.000000,300 ]] || { echo "Unexpected picture: $picture" >&2; exit 1; }
sound=$(ffprobe -v error -select_streams a \
    -show_entries stream=codec_name,sample_rate,channels,duration -of csv=p=0 "$output")
[[ "$sound" == aac,48000,2,5.000000 ]] || { echo "Unexpected sound: $sound" >&2; exit 1; }
ffmpeg -nostdin -v error -xerror -i "$output" -f null -
printf 'Verified five-second corner sample with 720p60 picture and stereo sound.\n'
