#!/bin/bash
set -euo pipefail

cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
output="${1:-$work/performance}"
if [[ $# == 0 ]]; then
    concepts/duel/render-animatic --production "$output"
fi
[[ -s "$output/performance.blend" && -s "$output/guide.wav" && -s "$output/timeline.json" ]]
picture=$(ffprobe -v error -select_streams v -count_frames \
    -show_entries stream=width,height,avg_frame_rate,duration,nb_read_frames -of csv=p=0 \
    "$output/performance.mp4")
[[ "$picture" == "768,432,24/1,8.000000,192" ]]
sound=$(ffprobe -v error -select_streams a \
    -show_entries stream=sample_rate,channels,start_time,duration -of csv=p=0 \
    "$output/performance.mp4")
[[ "$sound" == "48000,2,0.000000,8.000000" ]]
ffmpeg -v error -xerror -i "$output/performance.mp4" -f null -
python3 tests/duel-animatic-sync.py "$output" 76 --movie performance.mp4
