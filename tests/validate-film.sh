#!/bin/bash
set -euo pipefail

cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
cp -R films/esmer-market "$work/film"
cp "$work/film/end-card.json" "$work/film/base.json"
timeline="$work/film/end-card.json"
output="$work/new.mp4"

reject() {
    local diagnostic=$1
    shift
    if ./render-film "$@" > "$work/stdout" 2> "$work/stderr"; then
        echo "Render accepted invalid input. Expected '$diagnostic'." >&2
        exit 1
    fi
    if [[ -s "$work/stdout" ]] || ! grep -Fq "$diagnostic" "$work/stderr"; then
        echo "Expected empty stdout and diagnostic '$diagnostic'." >&2
        cat "$work/stderr" >&2
        exit 1
    fi
}

reject_edit() {
    jq "$1" "$work/film/base.json" > "$timeline"
    reject "$2" "$timeline" preview "$output"
    [[ ! -e "$output" ]]
}

reject_edit 'del(.beats[0].title)' 'Beat 1 title must be a nonempty string'
for duration in 0 -1; do
    reject_edit ".beats[0].duration = $duration" 'Beat 1 (Logo end card) duration must be positive'
done
reject_edit '.beats[0].duration = 0.02' 'Beat 1 (Logo end card) duration must be at least one frame'
reject_edit '.beats[0].duration = 16' 'Beat 1 (Logo end card) makes the timeline longer than 15 seconds'
reject_edit '.beats[0].motion = {name:"unknown"}' 'Beat 1 (Logo end card) has unknown motion'
reject_edit '.beats[0].motion = {name:"overshoot",amount:4}' 'Beat 1 (Logo end card) motion overshoot parameter "amount" must be between 0 and 3'
reject_edit '.beats[0].cues = [{time:3}]' 'Beat 1 (Logo end card) cue 1 time is outside its beat'
reject_edit '.beats[0].cues = [{time:-0.01}]' 'Beat 1 (Logo end card) cue 1 time is outside its beat'
reject_edit '.beats[0].cues = [{time:2.99}]' 'Beat 1 (Logo end card) cue 1 rounds outside its beat'
reject_edit '.assets.logo = "missing.png"' 'Beat 1 (Logo end card): missing asset logo'
reject_edit 'del(.assets.logo)' 'Beat 1 (Logo end card): missing asset logo'

cp "$work/film/base.json" "$timeline"
reject 'Cannot read timeline' "$work/missing.json" preview "$output"
reject 'Cannot read timeline' "$work/film" preview "$output"
printf '{' > "$work/broken.json"
reject 'Cannot read timeline' "$work/broken.json" preview "$output"
reject 'Unknown profile' "$timeline" missing "$output"
reject 'Output directory does not exist' "$timeline" preview "$work/dir/new.mp4"
[[ ! -e "$output" && ! -e "$work/dir" ]]

printf 'existing cut' > "$output"
cp "$output" "$work/original"
reject 'Output already exists' "$timeline" preview "$output"
cmp "$output" "$work/original"
