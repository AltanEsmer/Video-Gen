#!/bin/bash
set -euo pipefail

cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

fail() {
    echo "$1" >&2
    exit 1
}

still() {
    local output="$work/$1.png"
    shift
    [[ "$(./render-film "$@" "$output")" == "$output" ]] || fail "No still for: $*"
}

size() {
    ffprobe -v error -select_streams v:0 -show_entries stream=width,height -of csv=p=0 "$1"
}

# The box round every pixel of a decoded still that is brighter than a gray
# level, as "left top right bottom" with the right and bottom edges exclusive.
bright_box() {
    ffmpeg -nostdin -v error -xerror -i "$1" -pix_fmt gray -f rawvideo - | node -e '
        const [width, level] = process.argv.slice(1).map(Number);
        const chunks = [];
        process.stdin.on("data", chunk => chunks.push(chunk)).on("end", () => {
            const pixels = Buffer.concat(chunks);
            let left = Infinity, top = Infinity, right = -1, bottom = -1;
            for (let at = 0; at < pixels.length; at++) {
                if (pixels[at] <= level) continue;
                const x = at % width, y = Math.floor(at / width);
                left = Math.min(left, x); right = Math.max(right, x);
                top = Math.min(top, y); bottom = Math.max(bottom, y);
            }
            console.log(left, top, right + 1, bottom + 1);
        });
    ' "$2" "${3:-128}"
}

# Whether a "left top right bottom" box lies inside the box that follows it.
inside() {
    local left top right bottom
    read -r left top right bottom <<< "$1"
    (( left >= $2 && top >= $3 && right <= $4 && bottom <= $5 ))
}

# One pixel of a decoded still as rrggbb.
pixel() {
    ffmpeg -nostdin -v error -xerror -i "$1" -vf "crop=1:1:$2:$3,format=rgb24" -f rawvideo - | od -An -tx1 | tr -d ' \n'
}

fixture=films/kit-fixture
timeline="$fixture/formats.json"

# Each format with its preview size, its master size and its safe area as
# "left top right bottom" in the preview's pixels, which are frame units. The
# master draws the same frame one and a half times larger.
formats='9:16 720 1280 1080 1920 44 180 676 832
4:5 720 900 1080 1350 44 64 676 836
1:1 720 720 1080 1080 44 44 676 676
16:9 1280 720 1920 1080 64 72 1216 612'

# The kit fixture renders a settled still in every format at both profiles.
# The picture has the format's size, the brand kit's background reaches every
# corner, and everything brighter than the background sits in the safe area.
while read -r format width height master_width master_height left top right bottom; do
    name=${format/:/x}
    still "$name" "$timeline" preview --format "$format" --beat 1 --still 0.9
    [[ "$(size "$work/$name.png")" == "$width,$height" ]] ||
        fail "The $format preview still is $(size "$work/$name.png"), not $width × $height."
    for corner in '0 0' "$((width - 1)) 0" "0 $((height - 1))" "$((width - 1)) $((height - 1))"; do
        read -r x y <<< "$corner"
        [[ "$(pixel "$work/$name.png" "$x" "$y")" == 10151c ]] ||
            fail "The $format preview is not the brand kit's background at $x, $y."
    done
    box=$(bright_box "$work/$name.png" "$width" 40)
    inside "$box" "$left" "$top" "$right" "$bottom" ||
        fail "At $format the preview draws type at $box, outside the safe area $left $top $right $bottom."
    # The headline starts at the left of the content box, which is the safe
    # area kept two spacing units of 24 from each edge of the frame, and it is
    # centred between the top and bottom of the safe area.
    read -r box_left box_top box_right box_bottom <<< "$box"
    content_left=$(( left > 48 ? left : 48 ))
    (( box_left >= content_left && box_left <= content_left + 3 )) ||
        fail "At $format the headline starts $box_left from the left edge. Expected $content_left."
    (( box_top + box_bottom >= top + bottom - 12 && box_top + box_bottom <= top + bottom + 12 )) ||
        fail "At $format the headline spans rows $box_top to $box_bottom and is not centred between $top and $bottom."
    eval "wide_${name}=$(( box_right - box_left )) tall_${name}=$(( box_bottom - box_top ))"

    still "$name-master" "$timeline" master --format "$format" --beat 1 --still 0.9
    [[ "$(size "$work/$name-master.png")" == "$master_width,$master_height" ]] ||
        fail "The $format master still is $(size "$work/$name-master.png"), not $master_width × $master_height."
    box=$(bright_box "$work/$name-master.png" "$master_width" 40)
    inside "$box" $((left * 3 / 2)) $((top * 3 / 2)) $((right * 3 / 2)) $((bottom * 3 / 2)) ||
        fail "At $format the master draws type at $box, outside the safe area."
done <<< "$formats"

# Copy reflows to the frame. The landscape frame is wider than the others, so
# the same title takes fewer lines there and the headline is wider and shorter.
(( wide_9x16 <= 624 && wide_4x5 <= 624 && wide_1x1 <= 624 )) ||
    fail "A headline is wider than the 624 units between the margins of a 720 wide frame: $wide_9x16, $wide_4x5, $wide_1x1."
(( wide_16x9 > 720 && wide_16x9 <= 1152 )) ||
    fail "At 16:9 the headline is $wide_16x9 wide. Expected it to wrap to the 1152 units of the wider frame."
(( tall_16x9 < tall_1x1 - 80 )) ||
    fail "At 16:9 the headline is $tall_16x9 high and at 1:1 it is $tall_1x1. Expected fewer lines in the wider frame."
