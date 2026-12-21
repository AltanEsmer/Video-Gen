#!/bin/bash
set -euo pipefail

cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

fail() {
    echo "$1" >&2
    exit 1
}

# A 1 kHz stereo sine that peaks at −20 dBFS measures −20 LUFS, so a cue gain
# of +6 dB puts the 2-second cut at −14 LUFS without relying on the harness.
film="$work/film"
cp -R films/motion-study "$film"
ffmpeg -nostdin -v error -f lavfi -i 'aevalsrc=0.1*sin(2*PI*1000*t)|0.1*sin(2*PI*1000*t):s=48000:d=2' \
    -c:a flac "$film/audio/tone.flac"
jq '.assets += [{path:"audio/tone.flac",author:"Video-Gen",source:"Synthesized in test",licence:"Original"}]' \
   films/motion-study/credits.json > "$film/credits.json"
jq '.assets = {tone:"audio/tone.flac"} |
    .beats[0].cues = [{id:"score", time:0, asset:"tone", kind:"bed", gainDb:6}]' \
    films/motion-study/audio-original.json > "$film/base.json"
manifest="$film/film.json"
declare_target() {
    jq ".films[\"motion-study\"].loudness = $1" films/motion-study/film.json > "$manifest"
}

# Inside the tolerance the cut is published and verifies, reporting its level.
declare_target '{target:-14, tolerance:1}'
cut="$work/on-target.mp4"
[[ "$(./render-film "$film/base.json" preview "$cut")" == "$cut" ]] || fail 'A cut on its loudness target did not render.'
[[ "$(./verify-film "$film/base.json" preview "$cut" 2> "$work/levels")" == "$cut" ]] ||
    fail 'A cut on its loudness target did not verify.'
grep -Eq '^Integrated loudness -1[34]\.[0-9] LUFS, true peak -1[34]\.[0-9] dBTP$' "$work/levels" ||
    fail "Verification did not report about -14 LUFS: $(cat "$work/levels")"

reject() {
    local diagnostic=$1
    shift
    if "$@" > "$work/stdout" 2> "$work/stderr"; then
        fail "Accepted a mix off its target. Expected '$diagnostic'."
    fi
    if [[ -s "$work/stdout" ]] || ! grep -Eq -- "$diagnostic" "$work/stderr"; then
        cat "$work/stderr" >&2
        fail "Expected empty stdout and diagnostic '$diagnostic'."
    fi
}

# Outside the tolerance verification fails and reports the measured level.
declare_target '{target:-17, tolerance:1}'
reject 'verify-film: Integrated loudness -1[34]\.[0-9] LUFS is outside the target of -17 LUFS ± 1 LU' \
    ./verify-film "$film/base.json" preview "$cut"
declare_target '{target:-11, tolerance:1}'
reject 'verify-film: Integrated loudness -1[34]\.[0-9] LUFS is outside the target of -11 LUFS ± 1 LU' \
    ./verify-film "$film/base.json" preview "$cut"
declare_target '{target:-17, tolerance:3.5}'
[[ "$(./verify-film "$film/base.json" preview "$cut" 2>/dev/null)" == "$cut" ]] ||
    fail 'A wider tolerance did not accept the same cut.'

# The render command publishes nothing when its own mix misses the target.
declare_target '{target:-14, tolerance:1}'
jq '.beats[0].cues[0].gainDb = 2' "$film/base.json" > "$film/quiet.json"
reject 'render-film: Integrated loudness -1[78]\.[0-9] LUFS is outside the target of -14 LUFS ± 1 LU' \
    ./render-film "$film/quiet.json" preview "$work/quiet.mp4"
[[ ! -e "$work/quiet.mp4" ]] || fail 'A mix off its target was published.'
[[ -z "$(find "$work" -name '.video-gen-*')" ]] || fail 'A rejected render left its staging area behind.'
