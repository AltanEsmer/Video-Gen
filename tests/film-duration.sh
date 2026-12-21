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

reject() {
    local diagnostic=$1
    shift
    if "$@" > "$work/stdout" 2> "$work/stderr"; then
        fail "Accepted invalid input. Expected '$diagnostic'."
    fi
    if [[ -s "$work/stdout" ]] || ! grep -Fq -- "$diagnostic" "$work/stderr"; then
        cat "$work/stderr" >&2
        fail "Expected empty stdout and diagnostic '$diagnostic'."
    fi
}

film="$work/film"
cp -R films/motion-study "$film"
output="$work/rejected.png"
reject_timeline() {
    jq "$2" "$film/$1.json" > "$film/edit.json"
    reject "$3" ./render-film "$film/edit.json" preview "$output" --still 0
    [[ ! -e "$output" ]] || fail "A rejected render published $output."
}
accept_timeline() {
    local still="$work/accepted-$1-$RANDOM.png"
    jq "$2" "$film/$1.json" > "$film/edit.json"
    [[ "$(./render-film "$film/edit.json" preview "$still" --still 0)" == "$still" ]] || fail "$3"
}

# One frame past the raised maximum is rejected before drawing. The error
# names the beat that crosses the maximum, which need not be the last one.
reject_timeline thirty-seconds '.beats[5].duration = 5 + 1 / 30' \
    'render-film: Beat 6 (Rest) makes the timeline longer than 30 seconds'
reject_timeline thirty-seconds '.beats[3].duration = 16' \
    'render-film: Beat 4 (Return) makes the timeline longer than 30 seconds'
jq '.beats[5].duration = 5 + 1 / 30' "$film/thirty-seconds.json" > "$film/edit.json"
reject 'verify-film: Beat 6 (Rest) makes the timeline longer than 30 seconds' \
    ./verify-film "$film/edit.json" preview "$cut"

# A film that states no maximum keeps the 15-second default and its error text.
accept_timeline original '.beats[2].duration = 10' 'A 15-second cut was rejected at the default maximum.'
reject_timeline original '.beats[2].duration = 10 + 1 / 30' \
    'render-film: Beat 3 (Follow) makes the timeline longer than 15 seconds'
reject_timeline original '.beats[1].duration = 14' \
    'render-film: Beat 2 (Settle) makes the timeline longer than 15 seconds'
reject_timeline thirty-seconds '.film = "motion-study"' \
    'render-film: Beat 4 (Return) makes the timeline longer than 15 seconds'

# A film may raise its maximum as far as the 60-second ceiling and no further.
manifest="$film/film.json"
cp "$manifest" "$work/base-manifest.json"
set_maximum() {
    jq ".films[\"motion-study-long\"].maxDuration = $1" "$work/base-manifest.json" > "$manifest"
}
set_maximum 60
accept_timeline thirty-seconds '.beats[5].duration = 35' 'A 60-second cut was rejected at the ceiling.'
reject_timeline thirty-seconds '.beats[5].duration = 35 + 1 / 30' \
    'render-film: Beat 6 (Rest) makes the timeline longer than 60 seconds'
for maximum in 61 60.01 0 -30 '"30"' null true '[30]'; do
    set_maximum "$maximum"
    reject_timeline thirty-seconds . \
        'render-film: film.json film "motion-study-long" maxDuration must be a number of seconds above 0 and at most 60'
    reject 'verify-film: film.json film "motion-study-long" maxDuration must be' \
        ./verify-film "$film/thirty-seconds.json" preview "$cut"
done

# A film may also state a maximum below the default.
set_maximum 12.5
reject_timeline thirty-seconds . 'render-film: Beat 3 (Follow) makes the timeline longer than 12.5 seconds'
accept_timeline thirty-seconds '.beats |= .[0:2] | .beats[1].duration = 7.5' \
    'A 12.5-second cut was rejected at a 12.5-second maximum.'
