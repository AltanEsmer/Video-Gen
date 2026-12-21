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

# The target belongs to the full cut. A selected beat renders and verifies
# whatever its own level is, and verification says the target was not checked.
jq '.beats = [.beats[0] | .duration = 1, {title:"Second half", duration:1}]' "$film/base.json" > "$film/two-beats.json"
for beat in 1 2; do
    selected="$work/beat-$beat.mp4"
    [[ "$(./render-film "$film/two-beats.json" preview "$selected" --beat "$beat")" == "$selected" ]] ||
        fail "Beat $beat of a film with a loudness target did not render."
    [[ "$(./verify-film "$film/two-beats.json" preview "$selected" --beat "$beat" 2> "$work/levels")" == "$selected" ]] ||
        fail "Beat $beat of a film with a loudness target did not verify."
    grep -Fxq 'Loudness target -14 LUFS ± 1 LU applies to the full cut and was not checked for this beat' "$work/levels" ||
        fail "Verification of beat $beat did not say that the target was not checked."
done

# A film that declares no target is held to no level, as before.
cp films/motion-study/film.json "$manifest"
quiet="$work/quiet.mp4"
[[ "$(./render-film "$film/quiet.json" preview "$quiet")" == "$quiet" ]] || fail 'A film with no loudness target did not render.'
[[ "$(./verify-film "$film/quiet.json" preview "$quiet" 2> "$work/levels")" == "$quiet" ]] ||
    fail 'A film with no loudness target did not verify.'
[[ "$(wc -l < "$work/levels")" -eq 1 ]] && grep -Eq '^Integrated loudness -1[78]\.[0-9] LUFS, true peak ' "$work/levels" ||
    fail "Verification without a target changed its report: $(cat "$work/levels")"

# A film with no sound cues still carries a silent stereo track. Silence
# verifies without a target and misses any target a film declares.
jq 'del(.beats[0].cues)' "$film/base.json" > "$film/silent.json"
silent="$work/silent.mp4"
[[ "$(./render-film "$film/silent.json" preview "$silent")" == "$silent" ]] || fail 'A film with no sound cues did not render.'
[[ "$(ffprobe -v error -select_streams a:0 -show_entries stream=codec_name,sample_rate,channels,start_time,duration -of csv=p=0 "$silent")" == aac,48000,2,0.000000,2.000000 ]] ||
    fail 'A film with no sound cues has no 2-second stereo track.'
ffmpeg -nostdin -v error -xerror -i "$silent" -map 0:a:0 -f s16le "$work/silent.pcm"
[[ -s "$work/silent.pcm" && -z "$(tr -d '\0' < "$work/silent.pcm")" ]] || fail 'The track of a film with no sound cues is not silent.'
[[ "$(./verify-film "$film/silent.json" preview "$silent" 2> "$work/levels")" == "$silent" ]] ||
    fail 'A silent film with no loudness target did not verify.'
grep -Fxq 'Integrated loudness -70.0 LUFS, true peak −∞ dBTP' "$work/levels" ||
    fail "Verification of a silent film changed its report: $(cat "$work/levels")"
declare_target '{target:-14, tolerance:1}'
reject 'verify-film: Integrated loudness -70\.0 LUFS is outside the target of -14 LUFS ± 1 LU' \
    ./verify-film "$film/silent.json" preview "$silent"

# A target that cannot be read is rejected before drawing.
reject_target() {
    declare_target "$1"
    reject "render-film: film.json film \"motion-study\" loudness $2" \
        ./render-film "$film/base.json" preview "$work/rejected.png" --still 0
    [[ ! -e "$work/rejected.png" ]] || fail 'A film with an invalid loudness target was drawn.'
}
reject_target '-14' 'must be an object with a target and a tolerance'
reject_target '{target:-14}' 'tolerance must be above 0 and at most 5 LU'
reject_target '{tolerance:1}' 'target must be between −40 and −5 LUFS'
reject_target '{target:"-14", tolerance:1}' 'target must be between −40 and −5 LUFS'
reject_target '{target:14, tolerance:1}' 'target must be between −40 and −5 LUFS'
reject_target '{target:-14, tolerance:0}' 'tolerance must be above 0 and at most 5 LU'
reject_target '{target:-14, tolerance:-1}' 'tolerance must be above 0 and at most 5 LU'
reject_target '{target:-14, tolerance:1, units:"LUFS"}' 'has unknown setting "units"'
