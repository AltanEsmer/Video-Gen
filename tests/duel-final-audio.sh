#!/bin/bash
set -euo pipefail

cd "$(dirname "$0")/.."
picture=$1
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
cp concepts/duel/audio/final.json "$work/guide.json"
python3 concepts/duel/audio/mix.py "$work/guide.json" "$work/mix.wav"
properties=$(ffprobe -v error -show_entries stream=codec_name,sample_rate,channels,duration_ts \
    -of csv=p=0 "$work/mix.wav")
[[ "$properties" == "pcm_s16le,48000,2,384000" ]]
ffmpeg -nostdin -v error -xerror -i "$picture" -i "$work/mix.wav" -map 0:v:0 -map 1:a:0 \
    -c:v copy -c:a aac -ac 2 -ar 48000 "$work/final-audio.mp4"
ffmpeg -nostdin -v error -xerror -i "$work/final-audio.mp4" -f null -
ffmpeg -nostdin -hide_banner -nostats -xerror -i "$work/final-audio.mp4" -vn \
    -af 'silencedetect=n=-55dB:d=0.1,ebur128=peak=true:framelog=verbose' -f null - 2>"$work/levels"
if grep -Fq 'silence_start:' "$work/levels"; then
    echo "Unexpected sustained silence in the final mix." >&2
    exit 1
fi
awk '/^    Peak: / {peak=$2} END {exit !(peak ~ /^-?[0-9.]+$/ && peak < -1)}' "$work/levels"
python3 tests/duel-animatic-sync.py "$work" 76 --movie final-audio.mp4 --all-contacts
