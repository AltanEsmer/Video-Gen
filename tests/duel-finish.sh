#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
reject() {
    local expected=$1
    shift
    if concepts/duel/render-animatic "$work/none" "$@" >"$work/stdout" 2>"$work/error"; then
        exit 1
    fi
    grep -Fq -- "$expected" "$work/error"
    [[ ! -s "$work/stdout" && ! -e "$work/none" ]]
}
reject '--finish requires --production' --finish
reject 'mix WAV is missing' --production --finish --mix "$work/no.wav"
ffmpeg -nostdin -v error -f lavfi -i 'sine=duration=1' "$work/short.wav"
reject 'mix must be an eight-second 48 kHz stereo WAV' --production --finish --mix "$work/short.wav"
reject '--mix-cues requires --mix' --production --finish --mix-cues "$work/cues.json"
