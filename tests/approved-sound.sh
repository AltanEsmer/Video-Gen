#!/bin/bash
set -euo pipefail

cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

fail() {
    echo "$1" >&2
    exit 1
}

# The films whose sound was approved before beds could fade. Their timelines
# state no fades and their beds end with the cut, so their mix must stay the
# plain one: every recording added at its gain from its cue's sample, with
# nothing faded. FFmpeg builds that mix here without the harness.
approved=(
    films/motion-study/audio-original.json
    films/motion-study/audio-revision.json
    films/esmer-market/animatic-v1.json
    films/esmer-market/cut-v1.json
    films/esmer-market/cut-v2.json
)

plain_mix() {
    local timeline=$1 output=$2 directory total file delay gain graph='' labels='' count=0
    local inputs=()
    directory=$(dirname "$timeline")
    total=$(jq '[.beats[].duration * 30 | round] | add * 1600' "$timeline")
    while IFS=$'\t' read -r file delay gain; do
        inputs+=(-i "$directory/$file")
        graph+="[$count:a]aresample=48000,aformat=channel_layouts=stereo,adelay=delays=${delay}S:all=1,volume=${gain}dB[a$count];"
        labels+="[a$count]"
        count=$((count + 1))
    done < <(jq -r '.assets as $assets | [.beats[].duration * 30 | round] as $frames |
        .beats | to_entries[] | .key as $beat | .value.cues[]? | select(.asset) |
        [$assets[.asset], (($frames[:$beat] | add // 0) + (.time * 30 | round)) * 1600, (.gainDb // 0)] | @tsv' "$timeline")
    (( count > 0 )) || fail "$timeline has no sound cues."
    ffmpeg -nostdin -v error -xerror "${inputs[@]}" -filter_complex \
        "${graph}${labels}amix=inputs=$count:normalize=0,apad=whole_len=$total,atrim=end_sample=$total" \
        -f f32le "$output"
}

# Compares a cut's decoded mix with the plain mix in windows of 0.2 seconds.
# The AAC track differs from its source by under 7% of a window's level in
# these films. A fade leaves a difference of half the level or more.
matches_plain_mix() {
    ffmpeg -nostdin -v error -xerror -i "$1" -map 0:a:0 -f f32le "$1.pcm"
    node --input-type=module - "$2" "$1.pcm" <<'JS'
import { readFileSync } from 'node:fs';
const [plain, decoded] = process.argv.slice(2).map(path => readFileSync(path));
const window = 9600 * 2;
const samples = plain.length / 4;
if (!samples || decoded.length < plain.length) {
  console.error('The cut is shorter than its timeline.');
  process.exit(1);
}
for (let start = 0; start < samples; start += window) {
  const end = Math.min(samples, start + window);
  let level = 0;
  let difference = 0;
  for (let i = start; i < end; i++) {
    const expected = plain.readFloatLE(i * 4);
    level += expected ** 2;
    difference += (decoded.readFloatLE(i * 4) - expected) ** 2;
  }
  level = Math.sqrt(level / (end - start));
  difference = Math.sqrt(difference / (end - start));
  if (difference > 0.12 * level + 0.00005) {
    console.error(`The mix differs from the plain mix at ${(start / 96000).toFixed(1)} s: ` +
      `difference ${difference.toExponential(2)} against a level of ${level.toExponential(2)}.`);
    process.exit(1);
  }
}
JS
}

count=0
for timeline in "${approved[@]}"; do
    count=$((count + 1))
    cut="$work/cut-$count.mp4"
    plain_mix "$timeline" "$work/plain-$count.pcm"
    [[ "$(./render-film "$timeline" preview "$cut")" == "$cut" ]] || fail "$timeline did not render."
    matches_plain_mix "$cut" "$work/plain-$count.pcm" || fail "The sound of $timeline changed."
    [[ "$(./verify-film "$timeline" preview "$cut" 2> "$work/levels")" == "$cut" ]] || fail "$timeline did not verify."
    [[ "$(grep -c . "$work/levels")" -eq "$(( 1 + $(jq '[.beats[].cues[]? | select(.kind == "transient")] | length' "$timeline") ))" ]] ||
        fail "Verification of $timeline changed its report: $(cat "$work/levels")"
done

# The comparison would notice a fade: the same bed with a fade-out of
# 0.2 seconds no longer matches the plain mix.
cp -R films/motion-study "$work/film"
jq '.beats[0].cues[0].fadeOut = 0.2' films/motion-study/audio-original.json > "$work/film/faded.json"
faded="$work/faded.mp4"
[[ "$(./render-film "$work/film/faded.json" preview "$faded")" == "$faded" ]] || fail 'The faded copy did not render.'
if matches_plain_mix "$faded" "$work/plain-1.pcm" 2> "$work/difference"; then
    fail 'The comparison did not notice a fade-out of 0.2 seconds.'
fi
grep -Fq 'differs from the plain mix at 1.8 s' "$work/difference" ||
    fail "The faded copy differs somewhere other than its last 0.2 seconds: $(cat "$work/difference")"
