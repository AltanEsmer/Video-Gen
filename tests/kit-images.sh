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

# Edits are made to a copy of the fixture folder, beside its assets and credits.
film="$work/film"
cp -R "$fixture" "$film"
edit() {
    jq "$2" "$timeline" > "$film/$1.json"
}

# Contain shows the whole square image and leaves the rest of the screen in
# the surface colour.
edit phone-contain '.beats[0].component.fit = "contain"'
still phone-contain "$film/phone-contain.json" preview --beat 1 --still 1.2
picture=$(measure "$work/phone-contain.png" $image)
read -r found left top right bottom <<< "$picture"
for colour in $image; do
    (( $(count "$work/phone-contain.png" $colour) > 1000 )) || fail "Contain did not show the $colour field of the image."
done
(( right - left - (bottom - top) >= -2 && right - left - (bottom - top) <= 2 )) ||
    fail "Contain drew the square image $((right - left)) by $((bottom - top))."
inside 4 "$picture" "$(measure "$work/phone-contain.png" $surface)" || fail 'The contained image is not inside the phone.'

# A browser window holds the image under its bar. The screen is wider than
# the image, so cover crops the top and bottom bands.
muted=a8b3c2
still browser "$timeline" preview --beat 2 --still 1.2
picture=$(measure "$work/browser.png" $image)
frame=$(measure "$work/browser.png" $surface)
read -r found left top right bottom <<< "$picture"
read -r _ _ frame_top _ frame_bottom <<< "$frame"
(( found > 100000 )) || fail "The browser window shows $found pixels of the image."
(( (bottom - top) * 100 / (right - left) >= 60 && (bottom - top) * 100 / (right - left) <= 65 )) ||
    fail "The browser screen is $((right - left)) by $((bottom - top)), not 16 to 10."
(( top - frame_top >= 40 )) || fail "The browser window has $((top - frame_top)) rows of bar above its screen."
(( $(count "$work/browser.png" $magenta) > 1000 && $(count "$work/browser.png" $cyan) > 1000 )) ||
    fail 'Cover did not keep the sides of the image on a wide screen.'
(( $(count "$work/browser.png" $yellow $green) == 0 )) || fail 'Cover did not crop the top and bottom of the image on a wide screen.'

# The caption is drawn under the device in the muted text colour.
read -r _ _ _ _ caption_bottom < <(measure "$work/browser.png" $muted)
(( caption_bottom - bottom >= 30 )) || fail 'The browser window has no caption under it.'
edit no-caption 'del(.beats[1].component.caption)'
still no-caption "$film/no-caption.json" preview --beat 2 --still 1.2
read -r _ _ _ _ caption_bottom < <(measure "$work/no-caption.png" $muted)
read -r _ _ _ _ bottom < <(measure "$work/no-caption.png" $image)
(( caption_bottom - bottom <= 4 )) || fail 'A device frame without a caption drew one.'

# The colour of one pixel of a decoded still, as rrggbb.
pixel() {
    ffmpeg -nostdin -v error -xerror -i "$1" -vf "crop=1:1:$2:$3,format=rgb24" -f rawvideo - | od -An -tx1 | tr -d ' \n'
}

near() {
    node -e '
        const [a, b] = process.argv.slice(1).map(hex => hex.match(/../g).map(pair => parseInt(pair, 16)));
        process.exit(a.every((level, channel) => Math.abs(level - b[channel]) <= 3) ? 0 : 1);
    ' "$1" "$2"
}

# The rows or columns between each side of the image and the same side of
# the surface around it, when all four are within one of a length.
inset_by() {
    local length=$1 il it ir ib ol ot or ob side
    read -r _ il it ir ib <<< "$2"
    read -r _ ol ot or ob <<< "$3"
    for side in $((il - ol)) $((it - ot)) $((or - ir)) $((ob - ib)); do
        (( side >= length - 1 && side <= length + 1 )) || return 1
    done
}

# The image panel shows the image on a panel in the surface colour. The
# fixture's panel is 4 to 5 and contains the square image whole.
still panel "$timeline" preview --beat 3 --still 1.2
picture=$(measure "$work/panel.png" $image)
read -r found left top right bottom <<< "$picture"
for colour in $image; do
    (( $(count "$work/panel.png" $colour) > 1000 )) || fail "The panel did not show the $colour field of the image."
done
(( right - left - (bottom - top) >= -2 && right - left - (bottom - top) <= 2 )) ||
    fail "The panel drew the contained square image $((right - left)) by $((bottom - top))."
inside 20 "$picture" "$(measure "$work/panel.png" $surface)" || fail 'The contained image is not inside its panel.'
# Contain rounds the visible image, not only the slot around it: two pixels
# in from a corner of the contained image is still the panel.
near "$(pixel "$work/panel.png" $((left + 2)) $((top + 2)))" $surface || fail 'The contained image corner is not rounded.'
near "$(pixel "$work/panel.png" $((left + 7)) $((top + 7)))" $yellow || fail 'The contained image corner is rounded by more than the brand kit radius.'
read -r _ _ _ _ caption_bottom < <(measure "$work/panel.png" $muted)
(( caption_bottom - bottom >= 30 )) || fail 'The panel has no caption under it.'

# Cover fills the 4 to 5 panel. The image sits one spacing unit of 24 inside
# the panel, and its corners are rounded by the brand kit's radius of 16: two
# pixels in from a corner is still panel, and seven pixels in is image.
edit panel-cover '.beats[2].component.fit = "cover"'
still panel-cover "$film/panel-cover.json" preview --beat 3 --still 1.2
picture=$(measure "$work/panel-cover.png" $image)
read -r found left top right bottom <<< "$picture"
(( (right - left) * 100 / (bottom - top) >= 78 && (right - left) * 100 / (bottom - top) <= 82 )) ||
    fail "The covered panel image is $((right - left)) by $((bottom - top)), not 4 to 5."
inset_by 24 "$picture" "$(measure "$work/panel-cover.png" $surface)" ||
    fail "The image ($picture) is not one spacing unit inside its panel ($(measure "$work/panel-cover.png" $surface))."
near "$(pixel "$work/panel-cover.png" $((left + 2)) $((top + 2)))" $surface || fail 'The image corner is not rounded.'
near "$(pixel "$work/panel-cover.png" $((left + 7)) $((top + 7)))" $yellow || fail 'The image corner is rounded by more than the brand kit radius.'

# A brand kit edit restyles the panel and the timeline stays as it was.
saved=$(shasum "$film/panel-cover.json")
jq '.cornerRadius = 0' "$fixture/brand.json" > "$film/brand.json"
still panel-square "$film/panel-cover.json" preview --beat 3 --still 1.2
near "$(pixel "$work/panel-square.png" $((left + 2)) $((top + 2)))" $yellow || fail 'A brand kit radius of 0 left the image corner rounded.'
jq '.spacing = 36' "$fixture/brand.json" > "$film/brand.json"
still panel-wide "$film/panel-cover.json" preview --beat 3 --still 1.2
inset_by 36 "$(measure "$work/panel-wide.png" $image)" "$(measure "$work/panel-wide.png" $surface)" ||
    fail 'A brand kit spacing of 36 did not move the image 36 inside its panel.'
[[ "$(shasum "$film/panel-cover.json")" == "$saved" ]] || fail 'Restyling the panel changed the timeline.'
cp "$fixture/brand.json" "$film/brand.json"

# The panel takes the shape the beat states.
edit panel-wide-shape '.beats[2].component.aspect = 1.6 | .beats[2].component.fit = "cover"'
still panel-wide-shape "$film/panel-wide-shape.json" preview --beat 3 --still 1.2
read -r _ left top right bottom < <(measure "$work/panel-wide-shape.png" $image)
(( (right - left) * 100 / (bottom - top) >= 157 && (right - left) * 100 / (bottom - top) <= 163 )) ||
    fail "A panel of 1.6 drew its image $((right - left)) by $((bottom - top))."

# Settings that cannot be drawn are rejected before drawing with the beat's label.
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

rejected="$work/rejected.png"
reject_edit() {
    edit rejected "$1"
    reject "render-film: $2" ./render-film "$film/rejected.json" preview "$rejected" --still 0
    [[ ! -e "$rejected" ]] || fail "A rejected render published $rejected."
}

reject_edit '.beats[0].component.device = "tablet"' \
    'Beat 1 (Phone) component device-frame setting "device" must be one of phone, browser'
reject_edit '.beats[1].component.fit = "stretch"' \
    'Beat 2 (Browser) component device-frame setting "fit" must be one of cover, contain'
reject_edit '.beats[2].component.fit = "fill"' \
    'Beat 3 (Panel) component image-panel setting "fit" must be one of cover, contain'
for aspect in 0.49 2.01 '"wide"'; do
    reject_edit ".beats[2].component.aspect = $aspect" \
        'Beat 3 (Panel) component image-panel setting "aspect" must be between 0.5 and 2'
done
reject_edit '.beats[2].component.caption = ""' \
    'Beat 3 (Panel) component image-panel setting "caption" must be a nonempty string'
reject_edit '.beats[0].component.colour = "#000000"' 'Beat 1 (Phone) component device-frame has unknown setting "colour"'

# An image setting names one of the timeline's own image assets.
reject_edit '.beats[0].component.image = "screenshot"' \
    'Beat 1 (Phone) component device-frame setting "image" must name one of the timeline'"'"'s assets'
reject_edit '.beats[2].component.image = "images/screen.png"' \
    'Beat 3 (Panel) component image-panel setting "image" must name one of the timeline'"'"'s assets'
reject_edit '.beats[1].component.image = 7' \
    'Beat 2 (Browser) component device-frame setting "image" must name one of the timeline'"'"'s assets'
reject_edit '.beats[1].component.image = "brand.logo"' \
    'Beat 2 (Browser) component device-frame setting "image" must name one of the timeline'"'"'s assets'
reject_edit '.assets.type = "fonts/noto-sans-latin.woff2" | .beats[1].component.image = "type"' \
    'Beat 2 (Browser) component device-frame setting "image" must name a PNG, JPEG, WebP or SVG image'
printf 'not a picture' > "$film/images/broken.png"
jq '.assets += [{path: "images/broken.png", author: "Video-Gen", source: "Test file", licence: "Original"}]' \
    "$fixture/credits.json" > "$film/credits.json"
reject_edit '.assets.broken = "images/broken.png" | .beats[2].component.image = "broken"' \
    'Beat 3 (Panel) image asset "broken" cannot be decoded'
cp "$fixture/credits.json" "$film/credits.json"

# Image assets pass the same credits check as every other asset.
reject_edit '.assets.screen = "images/missing.png"' \
    'Beat 1 (Phone), Beat 2 (Browser), Beat 3 (Panel): missing asset screen at images/missing.png'
jq 'del(.assets[] | select(.path == "images/screen.png"))' "$fixture/credits.json" > "$film/credits.json"
reject_edit . 'Asset screen is missing from credits.json'
jq '(.assets[] | select(.path == "images/screen.png")).licence = "All rights reserved"' "$fixture/credits.json" > "$film/credits.json"
reject_edit . 'Unsupported licence for images/screen.png: All rights reserved'
jq '(.assets[] | select(.path == "images/screen.png")).licence = "CC-BY-4.0"' "$fixture/credits.json" > "$film/credits.json"
still credited "$film/rejected.json" preview --beat 1 --still 1.2
cp "$fixture/credits.json" "$film/credits.json"

# The master draws the same frame with more pixels.
still master-phone "$timeline" master --beat 1 --still 1.2
[[ "$(ffprobe -v error -show_entries stream=width,height -of csv=p=0 "$work/master-phone.png")" == 1080,1920 ]] ||
    fail 'The master still is not 1080 × 1920.'
read -r _ left top right bottom < <(measure "$work/phone.png" $image)
read -r _ master_left master_top master_right master_bottom < <(measure "$work/master-phone.png" $image)
for pair in "$left $master_left" "$top $master_top" "$right $master_right" "$bottom $master_bottom"; do
    read -r preview master <<< "$pair"
    (( master * 2 - preview * 3 >= -4 && master * 2 - preview * 3 <= 4 )) ||
        fail "The master frames the phone screen at $master where the preview has $preview."
done

# The first row of a decoded still that holds anything brighter than the
# background: the top of the device.
top_row() {
    ffmpeg -nostdin -v error -xerror -i "$1" -pix_fmt gray -f rawvideo - | node -e '
        const chunks = [];
        process.stdin.on("data", chunk => chunks.push(chunk)).on("end", () => {
            const pixels = Buffer.concat(chunks);
            console.log(Math.floor(pixels.findIndex(level => level > 40) / 720));
        });
    '
}

# The device enters with the brand kit's motion. A quarter of the way into
# the 0.8 seconds, ease-out-cubic has covered 1 − 0.75³ of the rise of two
# spacing units, which leaves 20 of its 48 rows to go, and the image is
# still partly faded.
still entering "$timeline" preview --beat 1 --still 0.2
rest=$(top_row "$work/phone.png")
entering=$(top_row "$work/entering.png")
(( entering - rest >= 18 && entering - rest <= 22 )) ||
    fail "A quarter into its entry the phone is $((entering - rest)) rows from rest. Expected about 20."
(( $(count "$work/entering.png" $image) == 0 )) || fail 'The phone is fully drawn a quarter into its entry.'

# The whole fixture renders and verifies at preview.
cut="$work/images.mp4"
[[ "$(./render-film "$timeline" preview "$cut")" == "$cut" ]] || fail 'The image fixture did not render a preview.'
[[ "$(ffprobe -v error -select_streams v:0 -show_entries stream=codec_name,width,height,r_frame_rate,nb_frames -of csv=p=0 "$cut")" == h264,720,1280,30/1,135 ]] ||
    fail 'The preview is not 135 frames of 720 × 1280.'
[[ "$(./verify-film "$timeline" preview "$cut" 2>/dev/null)" == "$cut" ]] || fail 'The preview did not verify.'

# Two renders decode to the same frames, also with outbound network denied.
frames() {
    ffmpeg -nostdin -v error -xerror -i "$1" -map 0:v:0 -f framemd5 "$1.md5"
}
frames "$cut"
repeat="$work/repeat.mp4"
[[ "$(./render-film "$timeline" preview "$repeat")" == "$repeat" ]] || fail 'The image fixture did not render twice.'
frames "$repeat"
cmp "$cut.md5" "$repeat.md5" || fail 'Two renders of the image fixture decode to different frames.'
if command -v sandbox-exec >/dev/null; then
    offline="$work/offline.mp4"
    [[ "$(sandbox-exec -p '(version 1)(allow default)(deny network-outbound)' \
        ./render-film "$timeline" preview "$offline")" == "$offline" ]] || fail 'The image fixture did not render offline.'
    frames "$offline"
    cmp "$cut.md5" "$offline.md5" || fail 'An offline render of the image fixture decodes to different frames.'
fi

# One beat renders and verifies at master.
master="$work/master.mp4"
[[ "$(./render-film "$timeline" master "$master" --beat 2)" == "$master" ]] || fail 'The image fixture did not render a master beat.'
[[ "$(ffprobe -v error -select_streams v:0 -show_entries stream=width,height,nb_frames -of csv=p=0 "$master")" == 1080,1920,45 ]] ||
    fail 'The master beat is not 45 frames of 1080 × 1920.'
[[ "$(./verify-film "$timeline" master "$master" --beat 2 2>/dev/null)" == "$master" ]] || fail 'The master beat did not verify.'
