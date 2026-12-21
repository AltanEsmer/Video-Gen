#!/bin/bash
set -euo pipefail

cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

fail() {
    echo "$1" >&2
    exit 1
}

# A film folder outside the repository. Its manifest declares a film under a
# name the shared harness has never seen, drawn by a scene module that only
# this folder holds. The Settle beat is blue here and terracotta in the study.
film="$work/elsewhere/sample film"
mkdir "$work/elsewhere"
cp -R films/motion-study "$film"
sed 's/#a44a33/#2040c0/' films/motion-study/scene.mjs > "$film/own-scene.mjs"
rm "$film/scene.mjs"
manifest="$film/film.json"
cat > "$manifest" <<'JSON'
{
  "films": {
    "sample-film": { "scene": "own-scene.mjs" }
  }
}
JSON
cp "$manifest" "$work/base-manifest.json"
timeline="$film/sample.json"
jq '.film = "sample-film"' films/motion-study/original.json > "$timeline"

still="$work/settle.png"
[[ "$(./render-film "$timeline" preview "$still" --beat 2 --still 0.5)" == "$still" ]] ||
    fail 'A film folder outside the repository did not render a still.'
ffmpeg -nostdin -v error -xerror -i "$still" -vf 'crop=32:32:0:0,scale=1:1,format=rgb24' -f rawvideo "$work/settle.rgb"
read -r red green blue < <(od -An -tu1 "$work/settle.rgb")
if (( blue <= red + 25 || blue <= green + 25 )); then
    fail "The copied film folder was not drawn by its own scene module (corner is $red $green $blue)."
fi

cut="$work/arrive.mp4"
[[ "$(./render-film "$timeline" preview "$cut" --beat 1)" == "$cut" ]] ||
    fail 'A film folder outside the repository did not render a cut.'
[[ "$(./verify-film "$timeline" preview "$cut" --beat 1 2>/dev/null)" == "$cut" ]] ||
    fail 'A film folder outside the repository did not verify its cut.'

reject() {
    local diagnostic=$1
    shift
    if "$@" > "$work/stdout" 2> "$work/stderr"; then
        fail "Accepted invalid input. Expected '$diagnostic'."
    fi
    if [[ -s "$work/stdout" ]] || ! grep -Fq -- "$diagnostic" "$work/stderr"; then
        cat "$work/stderr" >&2
        fail "Expected empty stdout and diagnostic '$diagnostic'."
    fi
}

output="$work/rejected.png"
reject_render() {
    reject "$1" ./render-film "$2" preview "$output" --still 0
    [[ ! -e "$output" ]] || fail "A rejected render published $output."
}

# A timeline can only name a film that its own folder declares.
jq '.film = "sample-other"' "$timeline" > "$film/undeclared.json"
reject_render 'Timeline names film "sample-other", which film.json next to it does not declare' "$film/undeclared.json"
reject 'Timeline names film "sample-other"' ./verify-film "$film/undeclared.json" preview "$cut"
jq 'del(.film)' "$timeline" > "$film/unnamed.json"
reject_render 'Timeline must name a film' "$film/unnamed.json"

reject_manifest() {
    jq "$1" "$work/base-manifest.json" > "$manifest"
    reject_render "$2" "$timeline"
}

# Modules load from inside the film folder only. A module outside it leaves a
# marker when it is loaded, so the rejection must come before the import.
outside="$work/elsewhere/outside.mjs"
cat > "$outside" <<JS
import { writeFileSync } from 'node:fs';
writeFileSync('$work/loaded', '');
export function validate() {}
JS
ln -s ../outside.mjs "$film/linked.mjs"
for path in ../outside.mjs linked.mjs "$outside" missing.mjs audio; do
    reject_manifest ".films[\"sample-film\"].scene = \"$path\"" \
        'film.json film "sample-film" scene must be a file inside the film folder'
    reject_manifest ".films[\"sample-film\"].validation = \"$path\"" \
        'film.json film "sample-film" validation must be a file inside the film folder'
done
[[ ! -e "$work/loaded" ]] || fail 'A validation module outside the film folder was loaded.'
reject_manifest 'del(.films["sample-film"].scene)' 'film.json film "sample-film" scene must be a file inside the film folder'

# A film's own rules live in its folder and use the motion vocabulary the harness supplies.
cat > "$film/rules.mjs" <<'JS'
export function validate(beats, { sampleMotion }) {
  if (beats.length !== 3) throw Error('The sample film needs three beats');
  if (sampleMotion(beats[0].motion, 1) !== 1) throw Error('Beat 1 motion must finish at 1');
}
JS
jq '.films["sample-film"].validation = "rules.mjs"' "$work/base-manifest.json" > "$manifest"
ruled="$work/ruled.png"
[[ "$(./render-film "$timeline" preview "$ruled" --still 0)" == "$ruled" ]] ||
    fail 'A timeline that follows its film’s own rules was rejected.'
jq 'del(.beats[2])' "$timeline" > "$film/two-beats.json"
reject_render 'The sample film needs three beats' "$film/two-beats.json"
jq '.beats[0].motion = {name:"spring-critical",frequency:0.5}' "$timeline" > "$film/unfinished.json"
reject_render 'Beat 1 motion must finish at 1' "$film/unfinished.json"

printf 'export const rules = [];\n' > "$film/no-rules.mjs"
reject_manifest '.films["sample-film"].validation = "no-rules.mjs"' \
    'film.json film "sample-film" validation module must export a validate function'
printf 'export function validate( {\n' > "$film/broken-rules.mjs"
reject_manifest '.films["sample-film"].validation = "broken-rules.mjs"' \
    'film.json film "sample-film" validation module cannot be loaded'

# A misspelt setting must not silently drop a film's validation.
reject_manifest '.films["sample-film"].validaton = "rules.mjs"' \
    'film.json film "sample-film" has unknown setting "validaton"'

# Required asset names come from the manifest.
jq '.films["sample-film"].requiredAssets = ["mark"]' "$work/base-manifest.json" > "$manifest"
reject_render 'missing asset mark' "$timeline"
reject_manifest '.films["sample-film"].requiredAssets = "mark"' \
    'film.json film "sample-film" requiredAssets must be an array of asset names'

reject_manifest '.films["sample-film"] = "own-scene.mjs"' 'film.json film "sample-film" must be an object'
reject_manifest '.films = ["sample-film"]' 'film.json films must map film names to their declarations'
printf '{' > "$manifest"
reject_render 'Cannot read film.json' "$timeline"
rm "$manifest"
reject_render 'Missing film.json next to the timeline' "$timeline"

# Esmer Market keeps its own cue-order and camera-ramp rules, word for word.
cp -R films/esmer-market "$work/market"
reject_market() {
    jq "$2" "$work/market/$1.json" > "$work/market/edit.json"
    reject_render "$3" "$work/market/edit.json"
}
for version in animatic-v1 cut-v1 cut-v2; do
    reject_market "$version" '.beats[1].cues[1].time = 1.001' \
        'render-film: Beat 2 (Aisle reveal) cue produce must fall at least one frame after counter'
done
reject_market animatic-v1 '.beats[2].cues[1].time = 0.1' \
    'render-film: Beat 3 (Closing card) cue settle must fall at least one frame after plaque'
for version in cut-v1 cut-v2; do
    reject_market "$version" '.beats[1].motion = {name:"spring-critical",frequency:0.5}' \
        'render-film: Beat 2 (Aisle reveal) motion must start at 0 and finish at 1'
    reject_market "$version" '.beats[0].cues[3].motion = {name:"spring-critical",frequency:0.5}' \
        'render-film: Beat 1 glide cue motion must start at 0 and finish at 1'
    reject_market "$version" '.beats[1].cues[2].motion = {name:"spring-critical",frequency:0.5}' \
        'render-film: Beat 2 rise cue motion must start at 0 and finish at 1'
done

# The shared harness names no film and imports nothing from a film folder.
shared=(harness render-film verify-film contact-sheet)
for name in $(ls films; jq -r '.films | keys[]' films/*/film.json); do
    if grep -rnFw -- "$name" "${shared[@]}"; then
        fail "The shared harness names the film $name."
    fi
done
if grep -rnE "(import|from)[^;]*films/" "${shared[@]}"; then
    fail 'The shared harness imports from a film folder.'
fi

# Every saved timeline still renders and verifies from its folder's manifest.
count=0
for saved in films/*/*.json; do
    jq -e 'has("film") and has("beats")' "$saved" > /dev/null || continue
    count=$((count + 1))
    beat="$work/saved-$count.mp4"
    [[ "$(./render-film "$saved" preview "$beat" --beat 1)" == "$beat" ]] || fail "$saved did not render."
    [[ "$(./verify-film "$saved" preview "$beat" --beat 1 2>/dev/null)" == "$beat" ]] || fail "$saved did not verify."
done
(( count >= 11 )) || fail "Expected at least 11 saved timelines and found $count."
