#!/bin/bash
set -euo pipefail

cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
output="$work/cut.mp4"

reject() {
    local timeline=$1 diagnostic=$2
    printf '%s\n' "$timeline" > "$work/beat.json"
    if ./render "$work/beat.json" "$output" > "$work/stdout" 2> "$work/stderr"; then
        echo "Render accepted an invalid timeline." >&2
        exit 1
    fi
    if [[ -s "$work/stdout" || -e "$output" ]] || ! grep -Fq "$diagnostic" "$work/stderr"; then
        echo "Expected no cut and diagnostic '$diagnostic'." >&2
        cat "$work/stderr" >&2
        exit 1
    fi
}

reject '{"beats":[{"title":"Write","duration":1,"motion":"write"},{"duration":1,"motion":"write"}]}' \
    'Beat 2 title must be a nonempty string'
for duration in 0 -1; do
    reject "{\"beats\":[{\"title\":\"Write\",\"duration\":$duration,\"motion\":\"write\"}]}" \
        'Beat 1 duration must be a positive number'
done
reject '{"beats":[{"title":"Write","duration":0.001,"motion":"write"}]}' \
    'Beat 1 duration must produce a valid frame count'
reject '{"beats":[{"title":"Write","duration":1e300,"motion":"write"}]}' \
    'Beat 1 duration must produce a valid frame count'
reject '{"beats":[{"title":"Write","duration":1,"motion":"unknown"}]}' \
    'Beat 1 motion must be one of write, bounce or play'

printf '%s\n' '{"beats":[{"title":"Write","duration":1,"motion":"write"}]}' > "$work/beat.json"
[[ "$(./render "$work/beat.json" "$output")" == "$output" ]]
ffmpeg -nostdin -v error -xerror -i "$output" -f null -
