#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
if concepts/duel/render-animatic "$work/none" --cue clash=100 >"$work/stdout" 2>"$work/error"; then
    exit 1
fi
grep -Fq 'clash must fall within frames 49–96' "$work/error"
[[ ! -s "$work/stdout" && ! -e "$work/none" ]]

printf '%s\n' '{"beats":[]}' > "$work/invalid.json"
if concepts/duel/render-animatic "$work/none" --timeline "$work/invalid.json" >"$work/stdout" 2>"$work/error"; then
    exit 1
fi
grep -Fq 'the animatic requires four beats' "$work/error"
[[ ! -s "$work/stdout" && ! -e "$work/none" ]]
