#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
if concepts/duel/render "$work/missing.json" preview "$work/none.mp4" >"$work/stdout" 2>"$work/error"; then
    exit 1
fi
grep -F 'Missing or unreadable timeline' "$work/error"
[[ ! -s "$work/stdout" && ! -e "$work/none.mp4" ]]

study=concepts/duel
cp "$study/timeline.json" "$study/test-scene.blend" "$work/"
reject() {
    local expected=$1
    shift
    if "$study/render" "$@" >"$work/stdout" 2>"$work/error"; then
        printf 'Expected render to reject %s\n' "$expected" >&2
        exit 1
    fi
    grep -F "$expected" "$work/error"
    [[ ! -s "$work/stdout" && ! -e "$work/none.mp4" ]]
}

fixture="$work/timeline.json"
sed 's/"Approach"/""/' "$fixture" > "$work/title.json"
reject 'Beat 1 requires a title' "$work/title.json" preview "$work/none.mp4"
sed 's/"duration": 2/"duration": 0/' "$fixture" > "$work/duration.json"
reject 'Beat 1 (Approach) duration' "$work/duration.json" preview "$work/none.mp4"
sed 's/"approach"/"jump"/' "$fixture" > "$work/motion.json"
reject 'Beat 1 (Approach) has an unsupported motion' "$work/motion.json" preview "$work/none.mp4"
sed 's/"cue": 73/"cue": 40/' "$fixture" > "$work/cue.json"
reject 'Beat 2 (Block) cue must fall within that beat' "$work/cue.json" preview "$work/none.mp4"
sed '/"Finish"/s/"duration": 2/"duration": 4/' "$fixture" > "$work/total.json"
reject 'Timeline must span exactly 192 frames' "$work/total.json" preview "$work/none.mp4"
sed 's/test-scene.blend/no-scene.blend/' "$fixture" > "$work/scene.json"
reject 'Missing or unreadable scene resource' "$work/scene.json" preview "$work/none.mp4"
reject 'Unsupported output profile' "$fixture" sample "$work/none.mp4"

cut="$work/cut.mp4"
[[ "$("$study/render" "$fixture" preview "$cut")" == "$cut" ]]
[[ "$(ffprobe -v error -select_streams v -count_frames \
    -show_entries stream=width,height,avg_frame_rate,duration,nb_read_frames -of csv=p=0 "$cut")" == 768,432,24/1,8.000000,192 ]]
[[ "$(ffprobe -v error -select_streams a \
    -show_entries stream=sample_rate,channels,duration -of csv=p=0 "$cut")" == 48000,2,8.000000 ]]
ffmpeg -nostdin -v error -xerror -i "$cut" -map 0:v:0 -map 0:a:0 -f null -
fingerprint=$(shasum "$cut")
reject 'Output already exists' "$fixture" preview "$cut"
[[ "$(shasum "$cut")" == "$fingerprint" ]]
