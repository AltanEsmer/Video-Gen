#!/bin/bash
set -euo pipefail

cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
timeline=films/esmer-market/end-card.json
profile=master
master="$work/master.mp4"
./render-film "$timeline" "$profile" "$master"

reject() {
    local file=$1 diagnostic=$2
    if ./verify-film "$timeline" "$profile" "$file" > "$work/stdout" 2> "$work/stderr"; then
        echo "Verification accepted $file" >&2
        exit 1
    fi
    [[ ! -s "$work/stdout" ]]
    grep -Fq "$diagnostic" "$work/stderr"
}

ffmpeg -nostdin -v error -display_rotation 90 -i "$master" -map 0 -c copy -movie_timescale 48000 "$work/rotated.mp4"
reject "$work/rotated.mp4" 'display transform'
ffmpeg -nostdin -v error -display_hflip 1 -i "$master" -map 0 -c copy -movie_timescale 48000 "$work/flipped.mp4"
reject "$work/flipped.mp4" 'display transform'
ffmpeg -nostdin -v error -i "$master" -map 0 -c copy -movie_timescale 48000 "$work/movie.mov"
reject "$work/movie.mov" 'Expected an MP4'
ffmpeg -nostdin -v error -i "$master" -map 0:a:0 -map 0:v:0 -c copy -movie_timescale 48000 "$work/reordered.mp4"
[[ "$(./verify-film "$timeline" "$profile" "$work/reordered.mp4")" == "$work/reordered.mp4" ]]

# Preserve declared rates and duration while delaying only the second frame.
ffmpeg -nostdin -v error -i "$master" -map 0 -c copy -movie_timescale 48000 \
    -bsf:v 'setts=pts=PTS+if(eq(PTS\,512)\,15\,0)' "$work/uneven.mp4"
reject "$work/uneven.mp4" 'Picture frame 1 has presentation timestamp'
