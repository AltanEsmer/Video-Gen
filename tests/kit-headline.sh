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

# The first row of a decoded still that holds anything brighter than the
# background: the top of the accent rule.
top_row() {
    ffmpeg -nostdin -v error -xerror -i "$1" -pix_fmt gray -f rawvideo - | node -e '
        const width = Number(process.argv[1]);
        const chunks = [];
        process.stdin.on("data", chunk => chunks.push(chunk)).on("end", () => {
            const pixels = Buffer.concat(chunks);
            console.log(Math.floor(pixels.findIndex(level => level > 40) / width));
        });
    ' "$2"
}

still() {
    local output="$work/$1.png"
    shift
    [[ "$(./render-film "$@" "$output")" == "$output" ]] || fail "No still for: $*"
}

same_picture() {
    local name
    for name in "$1" "$2"; do
        ffmpeg -nostdin -v error -xerror -y -i "$work/$name.png" -pix_fmt rgb24 -f rawvideo "$work/$name.rgb"
    done
    cmp -s "$work/$1.rgb" "$work/$2.rgb"
}

# The headline enters with the brand kit's motion. The fixture's brand kit
# eases out over 0.8 seconds and each part rises two spacing units of 24. A
# quarter of the way in, ease-out-cubic has covered 1 − 0.75³ of the rise,
# which leaves 20 of its 48 rows to go.
rest=$(top_row "$settled" 720)
still entering "$timeline" preview --beat 1 --still 0.2
entering=$(top_row "$work/entering.png" 720)
(( entering - rest >= 18 && entering - rest <= 22 )) ||
    fail "A quarter into its entry the headline is $((entering - rest)) rows from rest. Expected about 20."

# The same edit to the brand kit's motion restyles the entry and leaves the
# settled picture alone. Linear motion has covered a quarter of the rise.
film="$work/film"
cp -R "$fixture" "$film"
jq '.motion.entry = {name: "linear"}' "$fixture/brand.json" > "$film/brand.json"
still linear "$film/headline.json" preview --beat 1 --still 0.2
linear=$(top_row "$work/linear.png" 720)
(( linear - rest >= 34 && linear - rest <= 38 )) ||
    fail "With a linear brand motion the headline is $((linear - rest)) rows from rest. Expected about 36."
still linear-settled "$film/headline.json" preview --beat 1 --still 1.5
same_picture settled linear-settled || fail 'A brand kit motion edit changed the settled headline.'
jq '.motion.entry = {name: "linear"} | .motion.duration = 0.4' "$fixture/brand.json" > "$film/brand.json"
still brisk "$film/headline.json" preview --beat 1 --still 0.2
brisk=$(top_row "$work/brisk.png" 720)
(( brisk - rest >= 22 && brisk - rest <= 26 )) ||
    fail "Halfway through a 0.4 second linear entry the headline is $((brisk - rest)) rows from rest. Expected about 24."
jq '.motion.entry = {name: "linear"} | .motion.stagger = 0' "$fixture/brand.json" > "$film/brand.json"
still together "$film/headline.json" preview --beat 1 --still 0.2
same_picture linear together && fail 'The brand kit stagger delay did not change the entry.'

# A beat may name its own motion in place of the brand kit's.
cp "$fixture/brand.json" "$film/brand.json"
jq '.beats[0].motion = {name: "linear"}' "$timeline" > "$film/own-motion.json"
still own-motion "$film/own-motion.json" preview --beat 1 --still 0.2
same_picture linear own-motion || fail 'A beat with its own motion did not enter with that motion.'

# The master draws the same frame with more pixels.
still master-settled "$timeline" master --beat 1 --still 1.5
[[ "$(ffprobe -v error -show_entries stream=width,height -of csv=p=0 "$work/master-settled.png")" == 1080,1920 ]] ||
    fail 'The master still is not 1080 × 1920.'
master_rest=$(top_row "$work/master-settled.png" 1080)
(( master_rest * 2 - rest * 3 >= -4 && master_rest * 2 - rest * 3 <= 4 )) ||
    fail "The master frames the headline at row $master_rest and the preview at row $rest."

# Unknown components and settings are rejected before drawing with the beat's label.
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
    jq "$1" "$timeline" > "$film/edit.json"
    reject "render-film: $2" ./render-film "$film/edit.json" preview "$rejected" --still 0
    [[ ! -e "$rejected" ]] || fail "A rejected render published $rejected."
}

reject_edit '.beats[0].component.name = "headlin"' 'Beat 1 (Promise) has unknown component "headlin"'
reject_edit '.beats[1].component.name = "../kit"' 'Beat 2 (Proof) has unknown component "../kit"'
reject_edit '.beats[0].component = "headline"' 'Beat 1 (Promise) component must be an object with a name'
reject_edit '.beats[0].component.subtitle = "Daha fazlası"' 'Beat 1 (Promise) component headline has unknown setting "subtitle"'
for size in 39 161 '"large"'; do
    reject_edit ".beats[1].component.titleSize = $size" \
        'Beat 2 (Proof) component headline setting "titleSize" must be between 40 and 160'
done
reject_edit '.beats[0].component.align = "right"' \
    'Beat 1 (Promise) component headline setting "align" must be one of left, center'
reject_edit 'del(.beats[0].component.title)' 'Beat 1 (Promise) component headline requires setting "title"'
reject_edit '.beats[0].component.label = ""' 'Beat 1 (Promise) component headline setting "label" must be a nonempty string'
reject_edit '.beats[0].motion = {name: "bounce"}' 'Beat 1 (Promise) has unknown motion "bounce"'
# A timeline carries no colour values.
reject_edit '.beats[0].component.colour = "#ff0000"' 'Beat 1 (Promise) component headline has unknown setting "colour"'

# The whole fixture renders and verifies at preview.
cut="$work/headline.mp4"
[[ "$(./render-film "$timeline" preview "$cut")" == "$cut" ]] || fail 'The kit fixture did not render a preview.'
[[ "$(ffprobe -v error -select_streams v:0 -show_entries stream=codec_name,width,height,r_frame_rate,duration,nb_frames -of csv=p=0 "$cut")" == h264,720,1280,30/1,4.000000,120 ]] ||
    fail 'The preview is not a four-second 720 × 1280 cut.'
[[ "$(./verify-film "$timeline" preview "$cut" 2>/dev/null)" == "$cut" ]] || fail 'The preview did not verify.'
jq '.beats[0].component.name = "headlin"' "$timeline" > "$film/edit.json"
reject 'verify-film: Beat 1 (Promise) has unknown component "headlin"' ./verify-film "$film/edit.json" preview "$cut"

# Two renders decode to the same frames, also with outbound network denied.
frames() {
    ffmpeg -nostdin -v error -xerror -i "$1" -map 0:v:0 -f framemd5 "$1.md5"
}
frames "$cut"
repeat="$work/repeat.mp4"
[[ "$(./render-film "$timeline" preview "$repeat")" == "$repeat" ]] || fail 'The kit fixture did not render twice.'
frames "$repeat"
cmp "$cut.md5" "$repeat.md5" || fail 'Two renders of the kit fixture decode to different frames.'
if command -v sandbox-exec >/dev/null; then
    offline="$work/offline.mp4"
    [[ "$(sandbox-exec -p '(version 1)(allow default)(deny network-outbound)' \
        ./render-film "$timeline" preview "$offline")" == "$offline" ]] || fail 'The kit fixture did not render offline.'
    frames "$offline"
    cmp "$cut.md5" "$offline.md5" || fail 'An offline render of the kit fixture decodes to different frames.'
fi

# One beat renders and verifies at master.
master="$work/master.mp4"
[[ "$(./render-film "$timeline" master "$master" --beat 2)" == "$master" ]] || fail 'The kit fixture did not render a master beat.'
[[ "$(ffprobe -v error -select_streams v:0 -show_entries stream=width,height,nb_frames -of csv=p=0 "$master")" == 1080,1920,60 ]] ||
    fail 'The master beat is not 60 frames of 1080 × 1920.'
[[ "$(./verify-film "$timeline" master "$master" --beat 2 2>/dev/null)" == "$master" ]] || fail 'The master beat did not verify.'
