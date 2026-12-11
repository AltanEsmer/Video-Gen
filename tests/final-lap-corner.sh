#!/bin/bash
set -euo pipefail

cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

render=concepts/final-lap/render
timeline=concepts/final-lap/animatic.json
output="$work/corner study.mp4"

[[ "$("$render" "$timeline" corner "$output")" == "$output" ]] || exit 1
picture=$(ffprobe -v error -select_streams v \
    -show_entries stream=codec_name,width,height,r_frame_rate,duration,nb_frames \
    -of csv=p=0 "$output")
[[ "$picture" == h264,1280,720,60/1,5.000000,300 ]] || { echo "Unexpected picture: $picture" >&2; exit 1; }
colour=$(ffprobe -v error -select_streams v \
    -show_entries stream=color_space,color_transfer,color_primaries -of csv=p=0 "$output")
[[ "$colour" == bt709,bt709,bt709 ]] || { echo "Unexpected SDR colour signals: $colour" >&2; exit 1; }
sound=$(ffprobe -v error -select_streams a \
    -show_entries stream=codec_name,sample_rate,channels,duration -of csv=p=0 "$output")
[[ "$sound" == aac,48000,2,5.000000 ]] || { echo "Unexpected sound: $sound" >&2; exit 1; }
ffmpeg -nostdin -v error -xerror -i "$output" -f null -

# Slow motion must preserve continuous movement in the decoded apex frames.
ffmpeg -nostdin -v error -ss 2.25 -i "$output" -an -frames:v 31 -f framemd5 "$work/apex.md5"
awk '!/^#/ {
    if ($NF == previous) repeated = 1
    previous = $NF
    frames++
}
END { exit !(frames == 31 && !repeated) }' "$work/apex.md5" ||
    { echo "Expected 31 distinct consecutive frames through the apex." >&2; exit 1; }

channel_level() {
    ffmpeg -nostdin -hide_banner -ss "$1" -i "$output" -vn \
        -af "atrim=duration=0.4,pan=mono|c0=c$2,volumedetect" -f null - 2>&1 |
        awk '/mean_volume:/ { print $(NF-1) }'
}
# Cars enter from screen right and travel to screen left past the microphone.
approach_left=$(channel_level 1.15 0)
approach_right=$(channel_level 1.15 1)
exit_left=$(channel_level 3.45 0)
exit_right=$(channel_level 3.45 1)
awk -v al="$approach_left" -v ar="$approach_right" -v el="$exit_left" -v er="$exit_right" \
    'BEGIN { exit !(ar != "" && al != "" && er != "" && el != "" && ar-al > 3 && el-er > 3) }' ||
    { echo "Expected the engines to sweep from right to left." >&2; exit 1; }
printf 'Verified five-second corner sample with 720p60 picture and stereo sound.\n'
