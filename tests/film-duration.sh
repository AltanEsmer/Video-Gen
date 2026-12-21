#!/bin/bash
set -euo pipefail

cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

fail() {
    echo "$1" >&2
    exit 1
}

# The long motion study raises its maximum to 30 seconds in its film manifest.
# Its cut fills that maximum exactly and is twice the 15-second default.
long=films/motion-study/thirty-seconds.json
cut="$work/thirty seconds.mp4"
SECONDS=0
[[ "$(./render-film "$long" preview "$cut")" == "$cut" ]] ||
    fail 'A film that raises its maximum did not render a 30-second cut.'
echo "30-second preview rendered in $SECONDS s" >&2
stream=$(ffprobe -v error -select_streams v:0 -show_entries stream=nb_frames,duration -of csv=p=0 "$cut")
[[ "$stream" == 30.000000,900 ]] || fail "Expected a 900-frame, 30-second cut and probed $stream."
ffmpeg -nostdin -v error -xerror -i "$cut" -f null - || fail 'The 30-second cut did not decode.'
[[ "$(./verify-film "$long" preview "$cut" 2>/dev/null)" == "$cut" ]] ||
    fail 'The 30-second cut did not verify.'
