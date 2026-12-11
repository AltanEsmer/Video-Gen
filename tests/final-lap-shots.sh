#!/bin/bash
set -euo pipefail

cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
shots=(tyre cockpit corner driver pass finish)
if (( $# )); then shots=("$@"); fi
for shot in "${shots[@]}"; do
    movie="$work/$shot.mp4"
    [[ "$(concepts/final-lap/render concepts/final-lap/animatic.json "$shot" "$movie")" == "$movie" ]] || exit 1
    [[ "$(ffprobe -v error -select_streams v -show_entries stream=width,height,r_frame_rate,nb_frames,duration -of csv=p=0 "$movie")" == 1280,720,60/1,5.000000,300 ]] || exit 1
    [[ "$(ffprobe -v error -select_streams a -show_entries stream=sample_rate,channels,duration -of csv=p=0 "$movie")" == 48000,2,5.000000 ]] || exit 1
    echo "Verified $shot"
done
