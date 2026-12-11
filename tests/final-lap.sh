#!/bin/bash
set -euo pipefail

cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
study=./concepts/final-lap/render
timeline=./concepts/final-lap/animatic.json

[[ "$("$study" "$timeline" draft "$work/cut.mp4")" == "$work/cut.mp4" ]]
[[ "$(ffprobe -v error -select_streams v -show_entries stream=width,height,r_frame_rate,duration,nb_frames -of csv=p=0 "$work/cut.mp4")" == 640,360,60/1,30.000000,1800 ]]
[[ "$(ffprobe -v error -select_streams a -show_entries stream=codec_name,sample_rate,channels -of csv=p=0 "$work/cut.mp4")" == aac,48000,2 ]]
ffmpeg -nostdin -v error -xerror -i "$work/cut.mp4" -f null -
