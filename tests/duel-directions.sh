#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
if concepts/duel/render-directions >"$work/stdout" 2>"$work/error"; then
    exit 1
fi
grep -Fq 'Usage:' "$work/error"
[[ ! -s "$work/stdout" ]]
