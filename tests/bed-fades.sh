#!/bin/bash
set -euo pipefail

cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

fail() {
    echo "$1" >&2
    exit 1
}

# A film folder with steady tones, so that any change in level between frames
# comes from the mix and not from the recording. The cut is 2 seconds long:
# one tone ends with it, one runs on past it and one stops halfway.
film="$work/film"
cp -R films/motion-study "$film"
tone() {
    ffmpeg -nostdin -v error -f lavfi -i "sine=frequency=330:sample_rate=48000:duration=$2" \
        -ac 2 -c:a flac "$film/audio/$1.flac"
    jq --arg path "audio/$1.flac" \
       '.assets += [{path:$path,author:"Video-Gen",source:"Synthesized in test",licence:"Original"}]' \
       "$film/credits.json" > "$work/credits.json"
    mv "$work/credits.json" "$film/credits.json"
}
tone exact 2
tone long 4
tone short 1
jq '.assets += {exact:"audio/exact.flac", long:"audio/long.flac", short:"audio/short.flac"} |
    .beats[0].cues = [{id:"score", time:0, asset:"exact", kind:"bed"}]' \
    films/motion-study/audio-original.json > "$film/base.json"

# Renders an edit of the base timeline and decodes its mix.
count=0
render() {
    count=$((count + 1))
    timeline="$film/edit-$count.json"
    cut="$work/cut-$count.mp4"
    jq "$1" "$film/base.json" > "$timeline"
    shift
    [[ "$(./render-film "$timeline" preview "$cut" "$@")" == "$cut" ]] || fail "$timeline did not render."
    ffmpeg -nostdin -v error -xerror -i "$cut" -map 0:a:0 -ac 1 -f f32le "$cut.pcm"
}

# The level of one picture frame of the last render, in millionths of full scale.
rms() {
    node --input-type=module - "$cut.pcm" "$1" <<'JS'
import { readFileSync } from 'node:fs';
const [path, frame] = process.argv.slice(2);
const pcm = readFileSync(path);
let power = 0;
for (let i = frame * 1600; i < (Number(frame) + 1) * 1600; i++) power += pcm.readFloatLE(i * 4) ** 2;
console.log(Math.round(1e6 * Math.sqrt(power / 1600)));
JS
}

# Compares a frame with the level the unfaded tone has in the decoded mix.
expect_level() {
    local frame=$1 low=$2 high=$3 measured
    measured=$(( $(rms "$frame") * 100 / full ))
    (( measured >= low && measured <= high )) ||
        fail "$4 Frame $frame measured $measured% of the full level, expected $low% to $high%."
}

# Without fades the tone holds one level from the first frame to the last.
render .
full=$(rms 30)
(( full > 50000 )) || fail 'The unfaded tone is missing from the decoded mix.'
for frame in 0 30 59; do
    expect_level "$frame" 90 110 'An unfaded bed changed level.'
done

# A bed fades in and out over the stated times.
render '.beats[0].cues[0] += {fadeIn:0.5, fadeOut:0.5}'
expect_level 0 0 25 'The bed did not fade in.'
expect_level 7 25 75 'The fade-in did not last half a second.'
expect_level 30 90 110 'The faded bed lost its level in the middle.'
expect_level 52 25 75 'The fade-out did not last half a second.'
expect_level 59 0 25 'The bed did not fade out.'
