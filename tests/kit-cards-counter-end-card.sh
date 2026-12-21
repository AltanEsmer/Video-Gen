#!/bin/bash
set -euo pipefail

cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

fail() {
    echo "$1" >&2
    exit 1
}

# Measurements of a decoded picture. Each reads a PNG still, or with a frame
# number one frame of a cut.
#   runs PICTURE column|row AT RRGGBB [FRAME]   the stretches of a column or row within
#                                               six levels of a colour, as start-end pairs
#   level PICTURE X Y [FRAME]                   the mean level of the red, green and blue
#                                               of one pixel
#   ink PICTURE FIRST LAST [FRAME]              the columns that hold bright pixels between
#                                               two rows, as start-end pairs
cat > "$work/measure.mjs" <<'JS'
import { execFileSync } from 'node:child_process';

const [measure, picture, ...rest] = process.argv.slice(2);
const wanted = { runs: 3, level: 2, ink: 2 }[measure];
const frame = rest[wanted];
const [width, height] = execFileSync('ffprobe', [
  '-v', 'error', '-select_streams', 'v:0', '-show_entries', 'stream=width,height', '-of', 'csv=p=0', picture,
], { encoding: 'utf8' }).trim().split(',').map(Number);
const pixels = execFileSync('ffmpeg', [
  '-nostdin', '-v', 'error', '-xerror', '-i', picture,
  ...(frame === undefined ? [] : ['-vf', `select=eq(n\\,${frame})`]),
  '-frames:v', '1', '-pix_fmt', 'rgb24', '-f', 'rawvideo', '-',
], { maxBuffer: width * height * 3 + 1 });
const at = (x, y) => [0, 1, 2].map(channel => pixels[(y * width + x) * 3 + channel]);

function stretches(length, matches) {
  const found = [];
  let start = null;
  for (let position = 0; position <= length; position++) {
    const inside = position < length && matches(position);
    if (inside && start === null) start = position;
    if (!inside && start !== null) {
      found.push(`${start}-${position - 1}`);
      start = null;
    }
  }
  return found.join(' ');
}

if (measure === 'runs') {
  const [axis, position, colour] = rest;
  const want = colour.match(/../g).map(pair => parseInt(pair, 16));
  const near = pixel => pixel.every((level, channel) => Math.abs(level - want[channel]) <= 6);
  console.log(axis === 'column'
    ? stretches(height, y => near(at(Number(position), y)))
    : stretches(width, x => near(at(x, Number(position)))));
} else if (measure === 'level') {
  const [x, y] = rest.map(Number);
  console.log(Math.round(at(x, y).reduce((sum, level) => sum + level) / 3));
} else {
  const [first, last] = rest.map(Number);
  console.log(stretches(width, x => {
    for (let y = first; y <= last; y++) {
      if (Math.min(...at(x, y)) > 150) return true;
    }
    return false;
  }));
}
JS
measure() {
    node "$work/measure.mjs" "$@"
}

fixture=films/kit-fixture
timeline="$fixture/cards-counter-end-card.json"

# A copy of the fixture with a brand kit whose background is black and whose
# surface is one flat grey, so the level of a pixel on a card is its opacity
# as a share of 96.
film="$work/film"
cp -R "$fixture" "$film"
jq '.colours.background = "#000000" | .colours.surface = "#606060" | .colours.mutedText = "#f5f1e8"' \
    "$fixture/brand.json" > "$film/brand.json"
cp "$film/brand.json" "$work/grey-brand.json"

stills=0
still() {
    stills=$((stills + 1))
    picture="$work/still-$stills.png"
    [[ "$(./render-film "$@" "$picture")" == "$picture" ]] || fail "No still for: $*"
}

# The card row draws its cards on the brand kit's surface colour, one below
# the other, in the order the beat lists them.
jq 'del(.beats[0].component.title)' "$timeline" > "$film/cards.json"
still "$film/cards.json" preview --beat 1 --still 2
cards=($(measure runs "$picture" column 660 606060))
(( ${#cards[@]} == 3 )) || fail "The card row shows ${#cards[@]} cards down its right edge, not 3: ${cards[*]}"

# Cards enter with the vocabulary's stagger at the brand kit's delay. The
# fixture's brand kit takes 0.8 seconds with a delay of 0.15. A quarter of
# the way in, the stagger motion has brought the first card to
# 1 − 0.75³ = 0.578, the second, which started at 0.15, to
# 1 − (1 − 0.1 ÷ 0.85)³ = 0.313, and the third has not started at 0.3.
card_levels() {
    local card levels=()
    for card in "${cards[@]}"; do
        levels+=("$(measure level "$picture" 660 $(( ${card%-*} + 60 )))")
    done
    echo "${levels[*]}"
}
expect_levels() {
    local found=($(card_levels))
    node -e '
        const [found, expected] = process.argv.slice(1).map(list => list.split(" ").map(Number));
        process.exit(expected.every((level, card) => Math.abs(found[card] - level) <= 3) ? 0 : 1);
    ' "${found[*]}" "$1" || fail "$2 Card levels are ${found[*]}, expected about $1."
}
still "$film/cards.json" preview --beat 1 --still 0.2
expect_levels '55 30 0' 'The cards did not enter in order with the stagger motion.'

# A brand kit edit moves the delay and leaves the timeline alone. With a delay
# of 0.3 the second card has not started either, and with none the three
# cards arrive together.
jq '.motion.stagger = 0.3' "$work/grey-brand.json" > "$film/brand.json"
still "$film/cards.json" preview --beat 1 --still 0.2
expect_levels '55 0 0' 'A longer brand kit delay did not hold the second card back.'
jq '.motion.stagger = 0' "$work/grey-brand.json" > "$film/brand.json"
still "$film/cards.json" preview --beat 1 --still 0.2
expect_levels '55 55 55' 'Without a brand kit delay the cards did not arrive together.'

# The brand kit's entry motion does not replace the stagger, and a beat's own
# motion does. Linear motion has brought the first card a quarter of the way
# and the second, 0.15 behind, to 0.1 ÷ 0.85 = 0.118.
jq '.motion.entry = {name: "linear"}' "$work/grey-brand.json" > "$film/brand.json"
still "$film/cards.json" preview --beat 1 --still 0.2
expect_levels '55 30 0' 'The brand kit entry motion replaced the stagger of the cards.'
cp "$work/grey-brand.json" "$film/brand.json"
jq '.beats[0].motion = {name: "linear"}' "$film/cards.json" > "$film/own-motion.json"
still "$film/own-motion.json" preview --beat 1 --still 0.2
expect_levels '24 11 0' 'A beat with its own motion did not bring its cards in with that motion.'

# The first frame of the beat shows no card, and the settled row holds still.
still "$film/cards.json" preview --beat 1 --still 0
expect_levels '0 0 0' 'A card is drawn before it enters.'
still "$film/cards.json" preview --beat 1 --still 0.8
expect_levels '96 96 96' 'The cards have not settled when the brand kit motion ends.'

# A title above the cards enters first, so each card waits one delay more.
jq '.beats[0]' "$timeline" | grep -Fq '"title": "Neler yapıyoruz"' || fail 'The fixture card row has no title.'
untitled=("${cards[@]}")
still "$film/cards-counter-end-card.json" preview --beat 1 --still 2
cards=($(measure runs "$picture" column 660 606060))
(( ${#cards[@]} == 3 && ${cards[0]%-*} > ${untitled[0]%-*} )) ||
    fail "A title did not move the cards down: ${cards[*]} against ${untitled[*]}."
still "$film/cards-counter-end-card.json" preview --beat 1 --still 0.2
expect_levels '30 0 0' 'The cards did not wait for the title.'

# In a row the cards stand side by side at one height.
jq '.beats[0].component.layout = "row" | .beats[0].component.cards |= .[0:2]' "$film/cards.json" > "$film/row.json"
still "$film/row.json" preview --beat 1 --still 2
side=($(measure runs "$picture" row 640 606060))
(( ${#side[@]} == 2 )) || fail "A row of two cards shows ${#side[@]} cards across the middle of the frame: ${side[*]}"

# Invalid card rows are rejected before drawing with the beat's label.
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

reject_edit 'del(.beats[0].component.cards)' 'Beat 1 (Services) component card-row requires setting "cards"'
reject_edit '.beats[0].component.cards |= .[0:1]' 'Beat 1 (Services) component card-row setting "cards" must list 2 to 4 cards'
reject_edit '.beats[0].component.cards |= . + . ' 'Beat 1 (Services) component card-row setting "cards" must list 2 to 4 cards'
reject_edit '.beats[0].component.cards = "Tasarım"' 'Beat 1 (Services) component card-row setting "cards" must list 2 to 4 cards'
reject_edit '.beats[0].component.cards[1] = "Yazılım"' 'Beat 1 (Services) component card-row setting "cards" card 2 must be an object with a title'
reject_edit 'del(.beats[0].component.cards[2].title)' 'Beat 1 (Services) component card-row setting "cards" card 3 title must be a nonempty string'
reject_edit '.beats[0].component.cards[0].body = ""' 'Beat 1 (Services) component card-row setting "cards" card 1 body must be a nonempty string'
reject_edit '.beats[0].component.cards[0].colour = "#ff0000"' 'Beat 1 (Services) component card-row setting "cards" card 1 has unknown setting "colour"'
reject_edit '.beats[0].component.layout = "grid"' 'Beat 1 (Services) component card-row setting "layout" must be one of auto, row, column'
reject_edit '.beats[0].component.icon = "star"' 'Beat 1 (Services) component card-row has unknown setting "icon"'
long='Bu kart, çerçevenin ayırdığı yere sığmayacak kadar uzun bir açıklama taşıyor ve satırları alt alta diziliyor.'
reject_edit ".beats[0].component.cards |= (. + [.[0]] | map(.body = \"$long $long\"))" \
    'Beat 1 (Services) component card-row is '
