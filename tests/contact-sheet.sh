#!/bin/bash
set -euo pipefail

cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

# A short landscape fixture with no audio exercises any-cut input.
ffmpeg -nostdin -v error -f lavfi -i testsrc2=s=320x180:r=30:d=1 -c:v libx264 "$work/cut.mp4"
sheet="$work/overview sheet.png"
[[ "$(./contact-sheet "$work/cut.mp4" "$sheet")" == "$sheet" ]]
[[ "$(ffprobe -v error -show_entries stream=codec_name -of csv=p=0 "$sheet")" == png ]]
ffmpeg -nostdin -v error -xerror -i "$sheet" -f null -

motion="$work/cue sheet.png"
[[ "$(./contact-sheet "$work/cut.mp4" "$motion" --cue 29 --step 3)" == "$motion" ]]
[[ "$(ffprobe -v error -show_entries stream=codec_name -of csv=p=0 "$motion")" == png ]]
ffmpeg -nostdin -v error -xerror -i "$motion" -f null -

if ./contact-sheet "$work/cut.mp4" "$work/outside.png" --cue 30 > "$work/stdout" 2> "$work/stderr"; then
    echo "Contact sheet accepted a cue outside the cut." >&2
    exit 1
fi
[[ ! -s "$work/stdout" && ! -e "$work/outside.png" ]]
grep -Fq 'Cue frame must be between 0 and 29' "$work/stderr"
