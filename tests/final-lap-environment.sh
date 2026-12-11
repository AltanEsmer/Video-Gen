#!/bin/bash
set -euo pipefail

cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
study=concepts/final-lap
cp "$study/render" "$study/Race.metal" "$study/driver-eyes.jpg" "$work/"
for asset in sky.jpg stands.jpg; do
    if "$work/render" "$study/animatic.json" tyre "$work/invalid.mp4" > "$work/stdout" 2> "$work/stderr"; then
        exit 1
    fi
    grep -Fq "Missing required picture asset: $asset" "$work/stderr" || exit 1
    [[ ! -s "$work/stdout" && ! -e "$work/invalid.mp4" ]] || exit 1
    cp "$study/$asset" "$work/"
done
