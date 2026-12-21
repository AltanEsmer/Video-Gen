#!/bin/bash
set -euo pipefail

cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

fail() {
    echo "$1" >&2
    exit 1
}

# The fixture's copy is longer than its place. The headline keeps type inside
# the frame less a margin of two spacing units of 24: columns 48 to 671 and
# rows 48 to 1231 of the preview.
fixture=films/kit-fixture
timeline="$fixture/fit-copy.json"
title=f5f1e8
muted=a8b3c2

still() {
    local output="$work/$1.png"
    shift
    [[ "$(./render-film "$@" "$output")" == "$output" ]] || fail "No still for: $*"
}

# The box around the pixels of a decoded still that are within three levels of
# a colour, as "left top right bottom". Without a colour, the box around every
# pixel that differs from the top left corner, which is background.
ink() {
    local width
    width=$(ffprobe -v error -show_entries stream=width -of csv=p=0 "$work/$1.png")
    ffmpeg -nostdin -v error -xerror -i "$work/$1.png" -pix_fmt rgb24 -f rawvideo - | node -e '
        const width = Number(process.argv[1]);
        const want = process.argv[2] && process.argv[2].match(/[0-9a-f]{2}/g).map(pair => parseInt(pair, 16));
        const chunks = [];
        process.stdin.on("data", chunk => chunks.push(chunk)).on("end", () => {
            const pixels = Buffer.concat(chunks);
            const matches = at => want
                ? want.every((level, channel) => Math.abs(pixels[at + channel] - level) <= 3)
                : [0, 1, 2].some(channel => Math.abs(pixels[at + channel] - pixels[channel]) > 8);
            let [left, top, right, bottom] = [Infinity, Infinity, -1, -1];
            for (let at = 0; at < pixels.length; at += 3) {
                if (!matches(at)) continue;
                const x = at / 3 % width;
                const y = Math.floor(at / 3 / width);
                left = Math.min(left, x);
                right = Math.max(right, x);
                top = Math.min(top, y);
                bottom = Math.max(bottom, y);
            }
            console.log(left, top, right, bottom);
        });
    ' "$width" "${2:-}"
}

# A single word that is wider than its box at the size asked for is drawn
# smaller, on one line. Centred in its box, the whole word clears both edges
# by the same amount, and it is reduced no further than it needs.
still word "$timeline" preview --beat 2 --still 1.5
read -r left top right bottom <<< "$(ink word "$title")"
(( left > 48 && right < 671 )) || fail "The long word spans columns $left to $right. Its box is columns 48 to 671."
(( (left - 48) - (671 - right) >= -6 && (left - 48) - (671 - right) <= 6 )) ||
    fail "The long word spans columns $left to $right, which is not centred in columns 48 to 671."
(( right - left >= 590 )) || fail "The long word is $((right - left)) columns wide. It was reduced more than its 624-column box needs."
(( bottom - top <= 110 )) || fail "The long word is $((bottom - top)) rows high, which is more than one line."
read -r left top right bottom <<< "$(ink word)"
(( left >= 48 && right <= 671 && top >= 48 && bottom <= 1231 )) ||
    fail "The long word's beat draws in columns $left to $right and rows $top to $bottom, outside its box."
