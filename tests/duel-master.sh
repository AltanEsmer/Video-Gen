#!/bin/bash
set -euo pipefail

cd "$(dirname "$0")/.."
picture=$1
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
if concepts/duel/verify-master "$picture" >"$work/stdout" 2>"$work/error"; then
    echo "Expected the master verifier to reject a preview." >&2
    exit 1
fi
grep -Fq 'Expected 3840 × 2160 master picture' "$work/error"
[[ ! -s "$work/stdout" ]]
