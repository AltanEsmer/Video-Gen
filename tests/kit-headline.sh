#!/bin/bash
set -euo pipefail

cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

fail() {
    echo "$1" >&2
    exit 1
}

# The fixture film is drawn by the kit's standard scene. Its folder holds a
# manifest, a brand kit, timelines and assets, and no scene module.
fixture=films/kit-fixture
[[ -z "$(find "$fixture" -name '*.mjs' -o -name '*.js')" ]] || fail 'The kit fixture has a scene module of its own.'
[[ "$(jq -r '.films["kit-fixture"].scene' "$fixture/film.json")" == kit:standard ]] ||
    fail 'The kit fixture does not name the standard scene.'
timeline="$fixture/headline.json"

# Pixels of a decoded still within three levels of a colour, as a count.
count_colour() {
    ffmpeg -nostdin -v error -xerror -i "$1" -pix_fmt rgb24 -f rawvideo - | node -e '
        const want = process.argv[1].match(/[0-9a-f]{2}/g).map(pair => parseInt(pair, 16));
        const chunks = [];
        process.stdin.on("data", chunk => chunks.push(chunk)).on("end", () => {
            const pixels = Buffer.concat(chunks);
            let count = 0;
            for (let at = 0; at < pixels.length; at += 3) {
                if (want.every((level, channel) => Math.abs(pixels[at + channel] - level) <= 3)) count++;
            }
            console.log(count);
        });
    ' "$2"
}

# The colour of the top left corner of a decoded still, as rrggbb.
corner() {
    ffmpeg -nostdin -v error -xerror -i "$1" -vf 'crop=8:8:0:0,scale=1:1,format=rgb24' -f rawvideo - | od -An -tx1 | tr -d ' \n'
}

near() {
    node -e '
        const [a, b] = process.argv.slice(1).map(hex => hex.match(/../g).map(pair => parseInt(pair, 16)));
        process.exit(a.every((level, channel) => Math.abs(level - b[channel]) <= 3) ? 0 : 1);
    ' "$1" "$2"
}

# A settled headline shows the brand kit's background, text, muted text and
# the accent the timeline names.
settled="$work/settled.png"
[[ "$(./render-film "$timeline" preview "$settled" --beat 1 --still 1.5)" == "$settled" ]] ||
    fail 'The kit fixture did not render a still.'
[[ "$(ffprobe -v error -show_entries stream=codec_name,width,height -of csv=p=0 "$settled")" == png,720,1280 ]] ||
    fail 'The preview still is not 720 × 1280.'
near "$(corner "$settled")" 10151c || fail "The background is $(corner "$settled"), not the brand kit's background."
(( $(count_colour "$settled" f5f1e8) > 2000 )) || fail 'The title is not drawn in the text colour.'
(( $(count_colour "$settled" a8b3c2) > 1000 )) || fail 'The label and supporting line are not drawn in the muted text colour.'
(( $(count_colour "$settled" ff7a4d) > 200 )) || fail 'The accent the timeline names is not drawn.'
(( $(count_colour "$settled" 4fd1a5) == 0 )) || fail 'An accent the timeline does not name is drawn.'
