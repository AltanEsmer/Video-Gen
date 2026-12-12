#!/bin/bash
set -euo pipefail

cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
study=./concepts/final-lap/render
timeline=./concepts/final-lap/animatic.json

[[ "$("$study" "$timeline" draft "$work/cut.mp4")" == "$work/cut.mp4" ]] || exit 1
[[ "$(ffprobe -v error -select_streams v -show_entries stream=width,height,r_frame_rate,duration,nb_frames -of csv=p=0 "$work/cut.mp4")" == 640,360,60/1,30.000000,1800 ]] || exit 1
[[ "$(ffprobe -v error -select_streams a -show_entries stream=codec_name,sample_rate,channels -of csv=p=0 "$work/cut.mp4")" == aac,48000,2 ]] || exit 1
ffmpeg -nostdin -v error -xerror -i "$work/cut.mp4" -f null -

reject() {
    local diagnostic=$1
    shift
    if "$study" "$@" >"$work/stdout" 2>"$work/stderr"; then
        printf 'Expected the command to reject %s\n' "$diagnostic" >&2
        exit 1
    fi
    [[ ! -s "$work/stdout" ]] || exit 1
    grep -Fq "$diagnostic" "$work/stderr" || exit 1
}
sed 's/"duration": 5/"duration": -1/' "$timeline" > "$work/invalid-duration.json"
reject 'Beat 1 (tyre) duration' "$work/invalid-duration.json" draft "$work/bad.mp4"
sed 's/"slow": 0.32/"slow": 0/' "$timeline" > "$work/invalid-speed.json"
reject 'Beat 3 (corner) slow-motion rate' "$work/invalid-speed.json" draft "$work/bad.mp4"
reject 'Missing or unreadable timeline' "$work/missing.json" draft "$work/bad.mp4"
reject 'Unsupported output profile' "$timeline" sky "$work/bad.mp4"
[[ ! -e "$work/bad.mp4" ]] || exit 1

mkdir "$work/no-assets"
cp "$study" "$work/no-assets/render"
if "$work/no-assets/render" "$timeline" draft "$work/bad.mp4" >"$work/stdout" 2>"$work/stderr"; then
    printf 'Expected missing local picture source to fail\n' >&2
    exit 1
fi
grep -Fq 'Missing required picture asset: Race.metal' "$work/stderr" || exit 1
[[ ! -s "$work/stdout" && ! -e "$work/bad.mp4" ]] || exit 1

fingerprint=$(shasum "$work/cut.mp4")
reject 'Output already exists' "$timeline" draft "$work/cut.mp4"
[[ "$(shasum "$work/cut.mp4")" == "$fingerprint" ]] || exit 1

# Delay the visor-to-wheel cut by 36 frames and check both decoded tracks.
sed 's/"cut": 2.2/"cut": 2.8/' "$timeline" > "$work/revision.json"
[[ "$("$study" "$work/revision.json" draft "$work/revised.mp4")" == "$work/revised.mp4" ]] || exit 1
[[ "$(shasum "$work/cut.mp4")" == "$fingerprint" ]] || exit 1

assert_cut() {
    local movie=$1 relative_time=$2
    ffmpeg -nostdin -hide_banner -ss 16.8 -i "$movie" -an -t 1.4 -vf scdet=t=4 -f null - 2>"$work/scene.log"
    awk -v expected="$relative_time" '
        /lavfi.scd.time:/ && $NF >= expected - 0.009 && $NF <= expected + 0.009 { found = 1 }
        END { exit !found }
    ' "$work/scene.log"
}
assert_cut "$work/cut.mp4" 0.4
assert_cut "$work/revised.mp4" 1.0

click_level() {
    ffmpeg -nostdin -hide_banner -ss "$2" -i "$1" -vn \
        -af 'atrim=duration=0.016667,bandpass=f=3200:w=200,volumedetect' -f null - 2>&1 |
        awk '/mean_volume:/ { print $(NF-1) }'
}
for movie in "$work/cut.mp4" "$work/revised.mp4"; do
    if [[ "$movie" == "$work/cut.mp4" ]]; then
        cue=17.2
        alternate=17.8
    else
        cue=17.8
        alternate=17.2
    fi
    on=$(click_level "$movie" "$cue")
    off=$(click_level "$movie" "$alternate")
    before=$(click_level "$movie" "$(awk -v t="$cue" 'BEGIN { printf "%.3f", t - 0.020 }')")
    awk -v on="$on" -v off="$off" -v before="$before" \
        'BEGIN { exit !(on > -30 && off < -40 && before < -40) }'
done

# Compare representative decoded frames in unrelated beats. Allow a small
# luma difference from compressing a different timeline.
for time in 4 22; do
    ffmpeg -nostdin -hide_banner -ss "$time" -i "$work/cut.mp4" \
        -ss "$time" -i "$work/revised.mp4" -filter_complex '[0:v][1:v]ssim' \
        -an -frames:v 1 -f null - 2>"$work/ssim.log"
    awk -F 'All:' '/All:/ && $2 + 0 >= 0.98 { same = 1 } END { exit !same }' "$work/ssim.log"
done

printf 'Verified Final Lap animatic and linked timing revision\n'
