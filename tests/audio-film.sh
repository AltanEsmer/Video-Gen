#!/bin/bash
set -euo pipefail

cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
fixture=films/motion-study

original="$work/original.mp4"
revision="$work/revision.mp4"
[[ "$(./render-film "$fixture/audio-original.json" preview "$original")" == "$original" ]]
shasum "$original" > "$work/original.sha"
[[ "$(./render-film "$fixture/audio-revision.json" preview "$revision")" == "$revision" ]]
shasum -c "$work/original.sha"

for cut in "$original" "$revision"; do
    [[ "$(ffprobe -v error -select_streams v:0 -show_entries stream=start_time,duration,nb_frames -of csv=p=0 "$cut")" == 0.000000,2.000000,60 ]]
    [[ "$(ffprobe -v error -select_streams a:0 -show_entries stream=codec_name,sample_rate,channels,start_time,duration -of csv=p=0 "$cut")" == aac,48000,2,0.000000,2.000000 ]]
    ffmpeg -nostdin -v error -xerror -i "$cut" -vf "select='eq(n,17)+eq(n,18)+eq(n,32)+eq(n,33)',crop=32:32:0:0,scale=1:1,format=rgb24" \
        -fps_mode passthrough -an -f rawvideo "$cut.rgb"
    ffmpeg -nostdin -v error -xerror -i "$cut" -map 0:a:0 -ac 1 -af 'highpass=f=800' -f f32le "$cut.pcm"
done

node --input-type=module - "$original" "$revision" <<'JS'
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';

function colors(path) {
  const pixels = readFileSync(path + '.rgb');
  assert.equal(pixels.length, 12);
  return [0, 3, 6, 9].map(offset => {
    const [red, green, blue] = pixels.subarray(offset, offset + 3);
    return red > blue + 90 && green > blue + 70;
  });
}

function peakFrame(path) {
  const pcm = readFileSync(path + '.pcm');
  let peak = 0;
  let frame = -1;
  for (let i = 0; i < 96000; i++) {
    const magnitude = Math.abs(pcm.readFloatLE(i * 4));
    if (magnitude > peak) {
      peak = magnitude;
      frame = Math.floor(i / 1600);
    }
  }
  assert.ok(peak > 0.15, 'Expected a clear tap in the decoded mix');
  return frame;
}

const [original, revision] = process.argv.slice(2);
assert.deepEqual(colors(original), [false, true, true, true]);
assert.deepEqual(colors(revision), [false, false, false, true]);
assert.equal(peakFrame(original), 18);
assert.equal(peakFrame(revision), 33);
JS

[[ "$(./verify-film "$fixture/audio-original.json" preview "$original" 2>"$work/levels")" == "$original" ]]
grep -Eq 'Integrated loudness .* LUFS, true peak .* dBTP' "$work/levels"
grep -Fq 'Transient change: frame 18 ' "$work/levels"

cp -R "$fixture" "$work/film"
jq '.beats[0].cues[1].time = 0.6333333333333333' "$fixture/audio-original.json" > "$work/film/late.json"
if ./verify-film "$work/film/late.json" preview "$original" >"$work/stdout" 2>"$work/error"; then
    echo 'Verification accepted a one-frame late cue in the timeline.' >&2
    exit 1
fi
[[ ! -s "$work/stdout" ]]
grep -Fq 'Transient "change" measured in frame 18, expected frame 19' "$work/error"

reject() {
    local expression=$1 diagnostic=$2
    jq "$expression" "$fixture/audio-original.json" > "$work/film/invalid.json"
    if ./render-film "$work/film/invalid.json" preview "$work/invalid.mp4" >"$work/stdout" 2>"$work/error"; then
        echo 'Render accepted an invalid audio timeline.' >&2
        exit 1
    fi
    [[ ! -s "$work/stdout" && ! -e "$work/invalid.mp4" ]]
    grep -Fq "$diagnostic" "$work/error"
}

reject '.assets.tap = "audio/missing.flac"' 'Beat 1 (Light and sound): missing asset tap'
reject '.beats[0].cues[1].asset = "absent"' 'cue 2 (change) is missing audio asset "absent"'
reject '.beats[0].cues[1].gainDb = 12' 'exceeds -1 dBTP'

# Beat verification uses the exported beat's clock. An earlier bed can overlap the beat.
jq '.beats[0] as $beat | .beats = [{title:"Lead-in", duration:1, cues:[$beat.cues[0]]}, ($beat | .cues = [$beat.cues[1]])]' \
   "$fixture/audio-original.json" > "$work/film/selected.json"
selected="$work/selected.mp4"
[[ "$(./render-film "$work/film/selected.json" preview "$selected" --beat 2)" == "$selected" ]]
[[ "$(./verify-film "$work/film/selected.json" preview "$selected" --beat 2 2>"$work/selected-levels")" == "$selected" ]]
grep -Fq 'Transient change: frame 18 ' "$work/selected-levels"

# A louder copy of a transient on the next frame cannot steal the first match.
jq '.beats[0].cues[1].gainDb = -19 |
    .beats[0].cues += [.beats[0].cues[1] | .id = "adjacent" | .time = 19 / 30 | .gainDb = -3]' \
    "$fixture/audio-original.json" > "$work/film/adjacent.json"
adjacent="$work/adjacent.mp4"
[[ "$(./render-film "$work/film/adjacent.json" preview "$adjacent")" == "$adjacent" ]]
./verify-film "$work/film/adjacent.json" preview "$adjacent" 2>"$work/adjacent-levels"
grep -Fq 'Transient change: frame 18 ' "$work/adjacent-levels"
grep -Fq 'Transient adjacent: frame 19 ' "$work/adjacent-levels"

# One decoded tap cannot prove two same-frame cues for that recording.
jq '.beats[0].cues += [.beats[0].cues[1] | .id = "duplicate"]' \
   "$fixture/audio-original.json" > "$work/film/duplicate.json"
if ./verify-film "$work/film/duplicate.json" preview "$original" >"$work/stdout" 2>"$work/error"; then
    echo 'Verification accepted two identical cues against a one-tap cut.' >&2
    exit 1
fi
[[ ! -s "$work/stdout" ]]
grep -Fq 'duplicates a transient from the same recording in frame 18' "$work/error"
reject '.beats[0].cues[1].gainDb = null' 'gainDb must be between −60 and 12'

reject_missing_cue() {
    local manifest=$1 cut=$2 id=$3
    if ./verify-film "$manifest" preview "$cut" >"$work/stdout" 2>"$work/error"; then
        echo "Verification accepted missing cue $id." >&2
        exit 1
    fi
    [[ ! -s "$work/stdout" ]]
    grep -Fq "Transient \"$id\"" "$work/error"
}

# A single loud tap cannot cover a quieter neighbour on either side.
jq 'del(.beats[0].cues[1])' "$work/film/adjacent.json" > "$work/film/only-later.json"
./render-film "$work/film/only-later.json" preview "$work/only-later.mp4"
reject_missing_cue "$work/film/adjacent.json" "$work/only-later.mp4" change

jq '.beats[0].cues[1].gainDb = -3 | .beats[0].cues[2].gainDb = -19' \
   "$work/film/adjacent.json" > "$work/film/earlier-louder.json"
jq 'del(.beats[0].cues[2])' "$work/film/earlier-louder.json" > "$work/film/only-earlier.json"
./render-film "$work/film/only-earlier.json" preview "$work/only-earlier.mp4"
reject_missing_cue "$work/film/earlier-louder.json" "$work/only-earlier.mp4" adjacent

# A steady-pitch ring's tail cannot establish an onset one frame later.
ffmpeg -nostdin -v error -f lavfi -i 'aevalsrc=0.25*exp(-20*t)*sin(2*PI*1000*t):s=48000:d=0.16' \
    -ac 2 -c:a flac "$work/film/audio/ring.flac"
jq '.assets += [{path:"audio/ring.flac",author:"Video-Gen",source:"Synthesized in test",licence:"Original"}]' \
   "$work/film/credits.json" > "$work/credits.json"
mv "$work/credits.json" "$work/film/credits.json"
jq '.assets.tap = "audio/ring.flac" | .beats[0].cues |= [.[1]]' \
   "$fixture/audio-original.json" > "$work/film/ring.json"
jq '.beats[0].cues[0].time = 19 / 30' "$work/film/ring.json" > "$work/film/ring-late.json"
./render-film "$work/film/ring.json" preview "$work/ring.mp4"
reject_missing_cue "$work/film/ring-late.json" "$work/ring.mp4" change
