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

# A long title wraps, then comes down in size until it takes no more than
# three lines. Three lines of the 88-unit title are 2 × 1.08 × 88 rows apart
# plus one line of type, about 310 rows. At full size this title took five.
still title "$timeline" preview --beat 1 --still 1.5
read -r left top right bottom <<< "$(ink title "$title")"
(( bottom - top <= 310 )) || fail "The long title is $((bottom - top)) rows high, which is more than three lines."
(( bottom - top >= 160 )) || fail "The long title is $((bottom - top)) rows high. It was reduced below its minimum size."
(( left >= 48 && right <= 671 )) || fail "The long title spans columns $left to $right. Its box is columns 48 to 671."
read -r left top right bottom <<< "$(ink title)"
(( left >= 48 && right <= 671 && top >= 48 && bottom <= 1231 )) ||
    fail "The long title's beat draws in columns $left to $right and rows $top to $bottom, outside its box."

# Edited copies of the fixture render from a copied film folder.
film="$work/film"
cp -R "$fixture" "$film"
edit() {
    jq "$2" "$timeline" > "$film/$1.json"
}

# A label keeps to one line and a supporting line to three, each by coming
# down in size. At full size this label took two lines and this supporting
# line four. One 28-unit line of capitals is under 40 rows high, and three
# 38-unit lines are 2 × 1.3 × 38 rows apart plus one line of type, about 150.
edit label '.beats[0].component |= (del(.supporting) | .label = "ÜRÜN TASARIMI VE YAZILIM GELİŞTİRME")'
still label "$film/label.json" preview --beat 1 --still 1.5
read -r left top right bottom <<< "$(ink label "$muted")"
(( bottom - top <= 40 )) || fail "The long label is $((bottom - top)) rows high, which is more than one line."
(( left >= 48 && right <= 671 && right - left >= 560 )) ||
    fail "The long label spans columns $left to $right. Its box is columns 48 to 671."
edit supporting '.beats[0].component |= (del(.label) |
    .supporting = "Destek satırı da kendi kutusunda kalır: önce satırlara bölünür, üç satırı aşarsa harfleri küçülür ve yine okunur.")'
still supporting "$film/supporting.json" preview --beat 1 --still 1.5
read -r left top right bottom <<< "$(ink supporting "$muted")"
(( bottom - top <= 150 && bottom - top >= 100 )) ||
    fail "The long supporting line is $((bottom - top)) rows high. Three lines are between 100 and 150."
(( left >= 48 && right <= 671 )) || fail "The long supporting line spans columns $left to $right. Its box is columns 48 to 671."

# The title gives way when the stack is taller than the box. With a spacing
# unit of 120 the box is columns 240 to 479 and rows 240 to 1039, and this
# headline at full size is more than 800 rows high.
jq '.spacing = 120' "$fixture/brand.json" > "$film/brand.json"
edit short '.beats |= [.[0] | .component = {name: "headline", label: "KISA", title: "Ya ya ya", titleSize: 160, supporting: "Kısa ve net bir söz yeter."}]'
still short "$film/short.json" preview --beat 1 --still 1.5
for colour in "$title" "$muted" 4fd1a5; do
    read -r left top right bottom <<< "$(ink short "$colour")"
    (( top >= 240 && bottom <= 1039 )) || fail "In a short box the headline draws $colour in rows $top to $bottom, outside rows 240 to 1039."
done
read -r left top right bottom <<< "$(ink short "$title")"
(( left >= 240 && right <= 479 )) || fail "In a short box the title spans columns $left to $right, outside columns 240 to 479."
(( bottom - top >= 300 )) || fail "In a short box the title is $((bottom - top)) rows high. It was reduced more than the box needs."
cp "$fixture/brand.json" "$film/brand.json"
