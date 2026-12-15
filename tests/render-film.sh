#!/bin/bash
set -euo pipefail

cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
timeline=films/esmer-market/end-card.json
output="$work/end card.mp4"

[[ "$(./render-film "$timeline" preview "$output")" == "$output" ]]
[[ "$(ffprobe -v error -select_streams v:0 -show_entries stream=codec_name,width,height,r_frame_rate,duration,nb_frames -of csv=p=0 "$output")" == h264,720,1280,30/1,3.000000,90 ]]
[[ "$(ffprobe -v error -select_streams a:0 -show_entries stream=codec_name,sample_rate,channels -of csv=p=0 "$output")" == aac,48000,2 ]]
ffmpeg -nostdin -v error -xerror -i "$output" -f null -

# Compare decoded pixels, independent of container metadata.
revision="$work/repeat.mp4"
[[ "$(./render-film "$timeline" preview "$revision" --beat 1)" == "$revision" ]]
for cut in "$output" "$revision"; do
    ffmpeg -nostdin -v error -xerror -i "$cut" -map 0:v:0 -f framemd5 "$cut.md5"
done
cmp "$output.md5" "$revision.md5"

still="$work/end card.png"
[[ "$(./render-film "$timeline" preview "$still" --still 1.125)" == "$still" ]]
[[ "$(ffprobe -v error -show_entries stream=codec_name,width,height -of csv=p=0 "$still")" == png,720,1280 ]]

# Deny outbound network connections for the complete process tree on macOS.
if command -v sandbox-exec >/dev/null; then
    offline="$work/offline.mp4"
    [[ "$(sandbox-exec -p '(version 1)(allow default)(deny network-outbound)' \
        ./render-film "$timeline" preview "$offline")" == "$offline" ]]
    ffmpeg -nostdin -v error -xerror -i "$offline" -map 0:v:0 -f framemd5 "$offline.md5"
    cmp "$output.md5" "$offline.md5"
fi
