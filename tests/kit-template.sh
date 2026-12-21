#!/bin/bash
set -euo pipefail

cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

fail() {
    echo "$1" >&2
    exit 1
}

# The template is a timeline of the kit fixture whose copy is still wrapped
# in placeholder brackets and whose image slots name no asset.
fixture=films/kit-fixture
template="$fixture/template.json"
film="$work/film"
cp -R "$fixture" "$film"

# Pixels of a decoded still within three levels of any of the given colours.
count() {
    local still=$1
    shift
    ffmpeg -nostdin -v error -xerror -i "$still" -pix_fmt rgb24 -f rawvideo - | node -e '
        const wanted = process.argv.slice(1).map(colour => colour.match(/../g).map(pair => parseInt(pair, 16)));
        const chunks = [];
        process.stdin.on("data", chunk => chunks.push(chunk)).on("end", () => {
            const pixels = Buffer.concat(chunks);
            let count = 0;
            for (let at = 0; at < pixels.length; at += 3) {
                if (wanted.some(want => want.every((level, channel) => Math.abs(pixels[at + channel] - level) <= 3))) count++;
            }
            console.log(count);
        });
    ' "$@"
}

still() {
    local output="$work/$1.png"
    shift
    [[ "$(./render-film "$@" "$output")" == "$output" ]] || fail "No still for: $*"
}

# The preview profile renders the template so that it can be reviewed.
cut="$work/template.mp4"
[[ "$(./render-film "$template" preview "$cut")" == "$cut" ]] || fail 'The template did not render at preview.'
[[ "$(ffprobe -v error -select_streams v:0 -show_entries stream=width,height,nb_frames -of csv=p=0 "$cut")" == 720,1280,135 ]] ||
    fail 'The template preview is not 135 frames of 720 × 1280.'
[[ "$(./verify-film "$template" preview "$cut" 2>/dev/null)" == "$cut" ]] || fail 'The template preview did not verify.'

# An empty slot is visibly empty: the frame is drawn in the surface colour
# with a dashed outline and a cross in the muted text colour, and no image.
surface=1b2430 muted=a8b3c2
image='2f6fed ffd600 00c853 e040fb 00e5ff'
jq 'del(.beats[1].component.caption)' "$template" > "$film/bare.json"
for beat in 2 3; do
    still "empty-$beat" "$film/bare.json" preview --beat "$beat" --still 1.2
    (( $(count "$work/empty-$beat.png" $surface) > 100000 )) || fail "Beat $beat does not draw its empty frame."
    (( $(count "$work/empty-$beat.png" $muted) > 1500 )) || fail "Beat $beat does not mark its slot as empty."
    (( $(count "$work/empty-$beat.png" $image) == 0 )) || fail "Beat $beat shows an image in an empty slot."
done

# The phone's speaker pill sits over the top of the screen, and the empty
# slot's dashed outline stays clear of it: the outline's top edge crosses the
# middle of the screen as a line, so that rows of the middle 80 columns hold
# many muted pixels below the pill.
rows=$(ffmpeg -nostdin -v error -xerror -i "$work/empty-2.png" -vf crop=80:130:320:200,format=rgb24 -f rawvideo - | node -e '
    const chunks = [];
    process.stdin.on("data", chunk => chunks.push(chunk)).on("end", () => {
        const pixels = Buffer.concat(chunks);
        let rows = 0;
        for (let row = 0; row < 130; row++) {
            let muted = 0;
            for (let column = 0; column < 80; column++) {
                const at = (row * 80 + column) * 3;
                if (Math.abs(pixels[at] - 0xa8) <= 3 && Math.abs(pixels[at + 1] - 0xb3) <= 3 && Math.abs(pixels[at + 2] - 0xc2) <= 3) muted++;
            }
            if (muted >= 20) rows++;
        }
        console.log(rows);
    });
')
(( rows >= 2 )) || fail "The speaker pill covers the top edge of the empty phone's outline ($rows rows of it show)."

# The master profile rejects the template before drawing and names the beat.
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
reject_master() {
    reject "render-film: $2" ./render-film "$1" master "$rejected" --still 0
    [[ ! -e "$rejected" ]] || fail "A rejected render published $rejected."
}

reject_master "$template" \
    'Beat 1 (Promise) component headline setting "label" is still the placeholder copy "[ETİKET]". The master profile needs the final copy'
reject 'render-film: Beat 1 (Promise) component headline setting "label" is still the placeholder copy "[ETİKET]"' \
    ./render-film "$template" master "$work/rejected.mp4"
[[ ! -e "$work/rejected.mp4" ]] || fail 'A rejected master was published.'
reject 'verify-film: Beat 1 (Promise) component headline setting "label" is still the placeholder copy "[ETİKET]"' \
    ./verify-film "$template" master "$cut"

# One fault at a time, in a timeline that is otherwise complete. Each edit
# is rejected at master and still renders at preview.
complete="$fixture/images.json"
fault() {
    jq "$1" "$complete" > "$film/fault.json"
    reject_master "$film/fault.json" "$2"
    still "fault-$((faults += 1))" "$film/fault.json" preview --still 0
}
faults=0
fault '.beats[1].component.caption = "[Altyazı]"' \
    'Beat 2 (Browser) component device-frame setting "caption" is still the placeholder copy "[Altyazı]"'
fault '.beats[2].component.caption = "  [Görsel açıklaması]\n"' \
    'Beat 3 (Panel) component image-panel setting "caption" is still the placeholder copy "[Görsel açıklaması]"'
fault 'del(.beats[0].component.image)' \
    'Beat 1 (Phone) component device-frame slot "image or footage" has no asset. The master profile needs one'
fault 'del(.beats[2].component.image)' \
    'Beat 3 (Panel) component image-panel slot "image" has no asset. The master profile needs one'
complete="$fixture/headline.json"
fault '.beats[1].component.title = "[Başlık]"' \
    'Beat 2 (Proof) component headline setting "title" is still the placeholder copy "[Başlık]"'

# Copy that only contains brackets is final copy, and a complete timeline
# renders at master.
jq '.beats[1].component.caption = "[Yeni] sürüm, tarayıcıda [beta]"' "$fixture/images.json" > "$film/bracketed.json"
still bracketed "$film/bracketed.json" master --beat 2 --still 1.2
[[ "$(ffprobe -v error -show_entries stream=width,height -of csv=p=0 "$work/bracketed.png")" == 1080,1920 ]] ||
    fail 'The master still is not 1080 × 1920.'
(( $(count "$work/bracketed.png" $image) > 100000 )) || fail 'The master still does not show the image.'

# A film with a scene module of its own keeps its on-screen text out of a
# master while it is still a placeholder.
study="$work/study"
cp -R films/motion-study "$study"
jq '.beats[0].text = ["Arrive", "[Subtitle]"]' films/motion-study/original.json > "$study/template.json"
reject_master "$study/template.json" \
    'Beat 1 (Arrive) text line 2 is still the placeholder copy "[Subtitle]". The master profile needs the final copy'
still study "$study/template.json" preview --still 0
