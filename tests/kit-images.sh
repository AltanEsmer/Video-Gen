#!/bin/bash
set -euo pipefail

cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

fail() {
    echo "$1" >&2
    exit 1
}

fixture=films/kit-fixture
timeline="$fixture/images.json"

# The fixture image is a square of five flat fields: a blue centre, a yellow
# band along the top, a green band along the bottom, and magenta and cyan
# bands down the left and right sides.
blue=2f6fed yellow=ffd600 green=00c853 magenta=e040fb cyan=00e5ff
image="$blue $yellow $green $magenta $cyan"
# The fixture brand kit's surface colour, which the frames are made of.
surface=1b2430

# Pixels of a decoded still within three levels of any of the given colours:
# their count, then the left, top, right and bottom of the box that holds them.
measure() {
    local still=$1
    shift
    ffmpeg -nostdin -v error -xerror -i "$still" -pix_fmt rgb24 -f rawvideo - | node -e '
        const [width, ...colours] = process.argv.slice(1);
        const wanted = colours.map(colour => colour.match(/../g).map(pair => parseInt(pair, 16)));
        const chunks = [];
        process.stdin.on("data", chunk => chunks.push(chunk)).on("end", () => {
            const pixels = Buffer.concat(chunks);
            let count = 0, left = Infinity, top = Infinity, right = -1, bottom = -1;
            for (let at = 0; at < pixels.length; at += 3) {
                if (!wanted.some(want => want.every((level, channel) => Math.abs(pixels[at + channel] - level) <= 3))) continue;
                const x = (at / 3) % width, y = Math.floor(at / 3 / width);
                count++;
                left = Math.min(left, x); right = Math.max(right, x);
                top = Math.min(top, y); bottom = Math.max(bottom, y);
            }
            console.log(count ? [count, left, top, right, bottom].join(" ") : "0 0 0 0 0");
        });
    ' "$(ffprobe -v error -show_entries stream=width -of csv=p=0 "$still")" "$@"
}

count() {
    local found
    read -r found _ < <(measure "$@")
    echo "$found"
}

still() {
    local output="$work/$1.png"
    shift
    [[ "$(./render-film "$@" "$output")" == "$output" ]] || fail "No still for: $*"
}

# Whether the box that holds one set of colours lies inside the box that
# holds another, with a margin on every side.
inside() {
    local margin=$1 inner=$2 outer=$3
    local il it ir ib ol ot or ob
    read -r _ il it ir ib <<< "$inner"
    read -r _ ol ot or ob <<< "$outer"
    (( il - ol >= margin && it - ot >= margin && or - ir >= margin && ob - ib >= margin ))
}

# A phone holds the image. The screen is taller than the square image, so
# cover fills it with the middle of the image and crops the side bands.
still phone "$timeline" preview --beat 1 --still 1.2
picture=$(measure "$work/phone.png" $image)
frame=$(measure "$work/phone.png" $surface)
read -r found left top right bottom <<< "$picture"
(( found > 100000 )) || fail "The phone shows $found pixels of the image."
inside 4 "$picture" "$frame" || fail "The image ($picture) is not inside the phone ($frame)."
(( (bottom - top) * 100 / (right - left) >= 205 && (bottom - top) * 100 / (right - left) <= 228 )) ||
    fail "The phone screen is $((right - left)) by $((bottom - top)), not 9 to 19.5."
(( $(count "$work/phone.png" $yellow) > 1000 && $(count "$work/phone.png" $green) > 1000 )) ||
    fail 'Cover did not keep the top and bottom of the image on a tall screen.'
(( $(count "$work/phone.png" $magenta $cyan) == 0 )) || fail 'Cover did not crop the sides of the image on a tall screen.'
