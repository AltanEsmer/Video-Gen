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
    rm -f "$output"
    [[ "$(./render-film "$@" "$output")" == "$output" ]] || fail "No still for: $*"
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

inside() {
    local left top right bottom
    read -r left top right bottom <<< "$1"
    (( left >= $2 && top >= $3 && right <= $4 && bottom <= $5 ))
}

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

fixture=films/kit-fixture
film="$work/film"
cp -R "$fixture" "$film"
timeline="$film/cards-counter-end-card.json"

# Every part of a component is fully in by the end of the brand kit's entry,
# whatever stagger delay the brand kit allows (0 to 0.45) and however many
# parts the component has. A card row with a title and four cards, a counter
# with its label, the end card and a headline each draw the same picture at
# 0.8 seconds, when the entry ends, as they do at 2.5 seconds and as they do
# without a stagger.
cp "$timeline" "$film/base.json"
jq '.beats[0].component.cards += [{"title": "Destek", "body": "Yayından sonra da"}]
    | .beats[0].component.cards |= map(.body = (.body // "Kısa açıklama"))
    | .beats[1].component.countDuration = 0.5
    | .beats += [{"title": "Promise", "duration": 3, "component": {"name": "headline", "label": "ETİKET", "title": "Başlık", "supporting": "Destek satırı"}}]' \
    "$film/base.json" > "$film/staggered.json"
cp "$fixture/brand.json" "$film/brand-original.json"
for delay in 0 0.25 0.34 0.45; do
    jq ".motion.stagger = $delay" "$film/brand-original.json" > "$film/brand.json"
    for beat in 1 2 3 4; do
        still "settled-$beat" "$film/staggered.json" preview --beat "$beat" --still 0.8
        still "later-$beat" "$film/staggered.json" preview --beat "$beat" --still 2.5
        # Without a stagger every part is in at once, which is the reference.
        [[ $delay != 0 ]] || cp "$work/later-$beat.png" "$work/reference-$beat.png"
        for picture in settled later; do
            cmp -s "$work/$picture-$beat.png" "$work/reference-$beat.png" ||
                fail "With a stagger delay of $delay a part of beat $beat is missing or not fully in at the $picture still."
        done
    done
done
cp "$film/brand-original.json" "$film/brand.json"

# 2, 3 and 4 cards with titles and one-line bodies, under a row title and the
# progress marker, are drawn inside the safe area in every format, and so are
# the counter and the end card.
formats='9:16 44 180 676 832
4:5 44 64 676 836
1:1 44 44 676 676
16:9 64 72 1216 612'
while read -r format left top right bottom; do
    name=${format/:/x}
    for count in 2 3 4; do
        jq ".beats[0].component.cards = (.beats[0].component.cards + [{\"title\": \"Destek\"}, {\"title\": \"Büyüme\"}])[0:$count]
            | .beats[0].component.cards |= map(.body = \"Tek satırlık açıklama\")" \
            "$film/base.json" > "$film/cards-$count.json"
        still "cards-$name-$count" "$film/cards-$count.json" preview --format "$format" --beat 1 --still 2
        still "cards-$name-$count-early" "$film/cards-$count.json" preview --format "$format" --beat 1 --still 0.8
        cmp -s "$work/cards-$name-$count.png" "$work/cards-$name-$count-early.png" ||
            fail "At $format a card is not fully in when the entry ends, with $count cards."
        box=$(bright_box "$work/cards-$name-$count.png" "$(ffprobe -v error -select_streams v:0 -show_entries stream=width -of csv=p=0 "$work/cards-$name-$count.png")" 40)
        inside "$box" "$left" "$top" "$right" "$bottom" ||
            fail "At $format $count cards draw at $box, outside the safe area $left $top $right $bottom."
    done
    for beat in 2 3; do
        still "beat-$name-$beat" "$timeline" preview --format "$format" --beat "$beat" --still 2.5
        width=$(ffprobe -v error -select_streams v:0 -show_entries stream=width -of csv=p=0 "$work/beat-$name-$beat.png")
        box=$(bright_box "$work/beat-$name-$beat.png" "$width" 40)
        inside "$box" "$left" "$top" "$right" "$bottom" ||
            fail "At $format beat $beat draws at $box, outside the safe area $left $top $right $bottom."
    done
done <<< "$formats"

# A long call to action shrinks before it fails, and one that cannot fit at
# its minimum size is an error that names it.
jq '.beats[2].component.callToAction = "Hemen şimdi bizimle iletişime geçin ve projenizi birlikte başlatalım"' "$timeline" > "$film/long.json"
still long "$film/long.json" preview --beat 3 --still 2.5
box=$(bright_box "$work/long.png" 720 40)
inside "$box" 44 180 676 832 || fail "A long call to action draws at $box, outside the safe area."
jq '.beats[2].component.callToAction = ("çok uzun " * 60)' "$timeline" > "$film/toolong.json"
reject 'callToAction' ./render-film "$film/toolong.json" preview "$work/toolong.png" --still 0
reject 'is too long for its place' ./render-film "$film/toolong.json" preview "$work/toolong.png" --still 0

# The progress marker is turned on by the timeline's progressMarker setting
# and by nothing else: a beat cannot name it.
jq '.beats[0].component = {"name": "progress-marker"}' "$timeline" > "$film/named.json"
reject 'Beat 1 (Services) has unknown component "progress-marker"' ./render-film "$film/named.json" preview "$work/named.png" --still 0

# Whether copy fits is decided in frame units, so the profiles agree. A card
# row too tall for its box is refused with the same overflow figure at the
# preview and at the master, which differ in pixels but not in frame units.
# Four cards in a column at 16:9 are a few units too tall at 60 % of full size.
jq '.beats[0].component.layout = "column" | .beats[0].component.cards = [range(4) | {title: "Tasarım ve yazılım hizmetleri ile büyüme", body: "Marka ve arayüz tasarımı, web ve mobil ürünler, ölçüm ve iyileştirme çalışmaları"}]' "$timeline" > "$film/tall.json"
overflow() {
    local message
    message=$(./render-film "$film/tall.json" "$1" "$work/tall-$1.png" --format 16:9 --beat 1 --still 0 2>&1 || true)
    [[ "$message" == *' units taller than the frame allows' ]] ||
        fail "A card row too tall for its box was not refused at $1 with its overflow figure: $message"
    echo "$message"
}
[[ "$(overflow preview)" == "$(overflow master)" ]] ||
    fail "The card row overflows by $(overflow preview) at the preview and $(overflow master) at the master."
