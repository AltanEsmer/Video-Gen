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

# A bed that is still playing when the cut ends fades out by itself, briefly.
render '.beats[0].cues[0].asset = "long"'
expect_level 0 90 110 'A bed that only fades out by itself changed its start.'
expect_level 50 90 110 'The automatic fade-out is not short.'
expect_level 59 0 25 'A bed cut off by the end of the cut did not fade out.'

# A stated fade-out replaces the automatic one and also ends with the cut.
render '.beats[0].cues[0] += {asset:"long", fadeOut:0.5}'
expect_level 44 90 110 'A stated fade-out started early.'
expect_level 52 25 75 'A stated fade-out on a bed cut off by the cut did not last half a second.'
expect_level 59 0 25 'A stated fade-out did not end with the cut.'
render '.beats[0].cues[0] += {asset:"long", fadeOut:0}'
expect_level 59 90 110 'A fade-out of zero did not keep the hard cut.'

# A bed that stops before the cut ends fades out towards the end of its recording.
render '.beats[0].cues[0] += {asset:"short", fadeOut:0.5}'
expect_level 14 90 110 'A short bed started its fade-out early.'
expect_level 22 25 75 'A short bed did not fade out over half a second.'
expect_level 29 0 25 'A short bed did not fade out by the end of its recording.'
expect_level 40 0 0 'A short bed sounded after its recording ended.'

# A selected beat is a window on the cut's mix. Fades keep their place in the
# cut, so the bed neither fades at the end of the first beat nor fades in again.
two_beats='.beats = [.beats[0] | .duration = 1 | .cues[0] += {asset:"long", fadeIn:0.5}, {title:"Second half", duration:1}]'
render "$two_beats" --beat 1
expect_level 0 0 25 'The first beat lost the fade-in.'
expect_level 29 90 110 'A bed faded out at the end of a selected beat while the cut goes on.'
[[ "$(./verify-film "$timeline" preview "$cut" --beat 1 2>/dev/null)" == "$cut" ]] ||
    fail 'A selected beat with a faded bed did not verify.'
render "$two_beats" --beat 2
expect_level 0 90 110 'The bed faded in again at the start of a later beat.'
expect_level 29 0 25 'The last beat did not end on the automatic fade-out.'

# Transients are still found on their frames over a faded bed.
render '.beats[0].cues = [(.beats[0].cues[0] + {asset:"long", gainDb:-12, fadeIn:0.9, fadeOut:0.9}),
                          {id:"change", time:0.6, asset:"tap", kind:"transient", gainDb:-5}]'
./verify-film "$timeline" preview "$cut" > "$work/stdout" 2> "$work/levels" ||
    fail 'A cut with a transient over a faded bed did not verify.'
grep -Fq 'Transient change: frame 18 ' "$work/levels" || fail 'The transient over a faded bed was not measured in frame 18.'

reject() {
    local diagnostic=$2
    jq "$1" "$film/base.json" > "$film/invalid.json"
    if ./render-film "$film/invalid.json" preview "$work/invalid.mp4" > "$work/stdout" 2> "$work/stderr"; then
        fail "Accepted an invalid fade. Expected '$diagnostic'."
    fi
    if [[ -s "$work/stdout" || -e "$work/invalid.mp4" ]] || ! grep -Fq -- "$diagnostic" "$work/stderr"; then
        cat "$work/stderr" >&2
        fail "Expected no output and diagnostic '$diagnostic'."
    fi
}

for setting in fadeIn fadeOut; do
    for value in -0.1 '"1"' null; do
        reject ".beats[0].cues[0].$setting = $value" \
            "Beat 1 (Light and sound) cue 1 (score) $setting must be zero or a positive number of seconds"
    done
    reject ".beats[0].cues += [{id:\"change\", time:0.6, asset:\"tap\", kind:\"transient\", $setting:0.1}]" \
        "Beat 1 (Light and sound) cue 2 (change) $setting applies to bed cues only"
done
reject '.beats[0].cues[0] += {fadeIn:1.5, fadeOut:0.75}' \
    'Beat 1 (Light and sound) cue 1 (score) fades take 2.25 s and the bed plays for only 2 s'
reject '.beats[0].cues[0] += {asset:"short", fadeOut:1.5}' \
    'Beat 1 (Light and sound) cue 1 (score) fades take 1.5 s and the bed plays for only 1 s'
