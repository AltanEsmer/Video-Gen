#!/bin/bash
set -euo pipefail

cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
output=${1:-"$work/corner HDR.mp4"}
[[ "$output" == /* ]] || { echo "Use an absolute output path." >&2; exit 1; }

[[ "$(concepts/final-lap/render concepts/final-lap/animatic.json corner-hdr "$output")" == "$output" ]]
picture=$(ffprobe -v error -select_streams v \
    -show_entries stream=codec_name,profile,width,height,sample_aspect_ratio,field_order,pix_fmt,color_range,color_space,color_transfer,color_primaries,r_frame_rate,duration,nb_frames \
    -of csv=p=0 "$output")
[[ "$picture" == "hevc,Main 10,3840,2160,1:1,yuv420p10le,tv,bt2020nc,smpte2084,bt2020,progressive,60/1,5.000000,300" ]] ||
    { echo "Unexpected HDR format: $picture" >&2; exit 1; }
sound=$(ffprobe -v error -select_streams a \
    -show_entries stream=codec_name,sample_rate,channels,duration -of csv=p=0 "$output")
[[ "$sound" == aac,48000,2,5.000000 ]]
ffmpeg -nostdin -v error -xerror -i "$output" -f null -
printf 'Verified native 4K HDR corner with 300 frames at 60 fps and stereo sound.\n'
