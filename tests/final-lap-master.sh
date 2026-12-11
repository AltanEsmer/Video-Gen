#!/bin/bash
set -euo pipefail

fail() { printf '%s\n' "$*" >&2; exit 1; }

cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
study=./concepts/final-lap/render
timeline=./concepts/final-lap/animatic.json

check_profiles() {
    for profile in master hd; do
        if "$study" "$work/no-timeline.json" "$profile" "$work/$profile.mp4" >"$work/stdout" 2>"$work/stderr"; then
            fail "Expected $profile to reject a missing timeline."
        fi
        grep -Fq 'Missing or unreadable timeline' "$work/stderr" ||
            { cat "$work/stderr" >&2; fail "Missing timeline diagnostic for $profile."; }
        [[ ! -s "$work/stdout" && ! -e "$work/$profile.mp4" ]] ||
            fail "$profile created output for invalid input."
    done
}

if [[ $# == 1 && "$1" == --profiles ]]; then
    check_profiles
    echo 'Verified the master and hd profile entry points.'
    exit 0
fi
fail "Usage: $0 --profiles"
