#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
if concepts/duel/render "$work/missing.json" preview "$work/none.mp4" >"$work/stdout" 2>"$work/error"; then
    exit 1
fi
grep -F 'Missing or unreadable timeline' "$work/error"
[[ ! -s "$work/stdout" && ! -e "$work/none.mp4" ]]
