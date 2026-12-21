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
#   count PICTURE RRGGBB [FRAME]                the number of pixels within six levels of a colour
cat > "$work/measure.mjs" <<'JS'
import { execFileSync } from 'node:child_process';

const [measure, picture, ...rest] = process.argv.slice(2);
const wanted = { runs: 3, level: 2, ink: 2, count: 1 }[measure];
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

const nearTo = colour => {
  const want = colour.match(/../g).map(pair => parseInt(pair, 16));
  return pixel => pixel.every((level, channel) => Math.abs(level - want[channel]) <= 6);
};

if (measure === 'count') {
  const near = nearTo(rest[0]);
  let count = 0;
  for (let y = 0; y < height; y++) {
    for (let x = 0; x < width; x++) {
      if (near(at(x, y))) count++;
    }
  }
  console.log(count);
} else if (measure === 'runs') {
  const [axis, position, colour] = rest;
  const near = nearTo(colour);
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
jq 'del(.beats[0].component.title) | .beats[0].component.cards |= map(.body = "Kısa açıklama")' "$timeline" > "$film/cards.json"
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
side=($(measure runs "$picture" row 442 606060))
(( ${#side[@]} == 2 )) || fail "A row of two cards shows ${#side[@]} cards across the middle of the content box: ${side[*]}"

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
reject_edit '.beats[0].component.layout = "stack"' 'Beat 1 (Services) component card-row setting "layout" must be one of auto, row, column, grid'
reject_edit '.beats[0].component.icon = "star"' 'Beat 1 (Services) component card-row has unknown setting "icon"'
long='Bu kart, çerçevenin ayırdığı yere sığmayacak kadar uzun bir açıklama taşıyor ve satırları alt alta diziliyor.'
reject_edit ".beats[0].component.cards |= (. + [.[0]] | map(.body = \"$long $long\"))" \
    'Beat 1 (Services) card 1 body "Bu kart'

# How far the shapes in the text colour of two pictures differ, as a share in thousandths
# of the pixels that are bright in either. Each picture is cropped to its
# shapes first, so the shapes may sit anywhere in the frame. With a
# frame number the second picture is one frame of a cut.
cat > "$work/differ.mjs" <<'JS'
import { execFileSync } from 'node:child_process';

function shapes(picture, frame) {
  const [width, height] = execFileSync('ffprobe', [
    '-v', 'error', '-select_streams', 'v:0', '-show_entries', 'stream=width,height', '-of', 'csv=p=0', picture,
  ], { encoding: 'utf8' }).trim().split(',').map(Number);
  const pixels = execFileSync('ffmpeg', [
    '-nostdin', '-v', 'error', '-xerror', '-i', picture,
    ...(frame === undefined ? [] : ['-vf', `select=eq(n\\,${frame})`]),
    '-frames:v', '1', '-pix_fmt', 'gray', '-f', 'rawvideo', '-',
  ], { maxBuffer: width * height + 1 });
  const bright = (x, y) => pixels[y * width + x] > 200;
  let [left, top, right, bottom] = [width, height, -1, -1];
  for (let y = 0; y < height; y++) {
    for (let x = 0; x < width; x++) {
      if (!bright(x, y)) continue;
      left = Math.min(left, x);
      right = Math.max(right, x);
      top = Math.min(top, y);
      bottom = Math.max(bottom, y);
    }
  }
  return { width: right - left + 1, height: bottom - top + 1, bright: (x, y) => x <= right - left && y <= bottom - top && bright(left + x, top + y) };
}

const [first, second, frame] = process.argv.slice(2);
const [a, b] = [shapes(first), shapes(second, frame)];
let either = 0;
let differing = 0;
for (let y = 0; y < Math.max(a.height, b.height); y++) {
  for (let x = 0; x < Math.max(a.width, b.width); x++) {
    const [inA, inB] = [a.bright(x, y), b.bright(x, y)];
    if (inA || inB) either++;
    if (inA !== inB) differing++;
  }
}
console.log(Math.round(1000 * differing / either));
JS
differ() {
    node "$work/differ.mjs" "$@"
}

# The same number set as a headline title: what the kit's type draws for
# those characters, made without the counter.
written() {
    jq --arg copy "$1" --argjson size "${2:-160}" --arg align "${3:-left}" \
        '.beats |= [.[0] | .component = {name: "headline", title: $copy, titleSize: $size, align: $align}]' \
        "$fixture/headline.json" > "$film/written.json"
    still "$film/written.json" preview --beat 1 --still 1.9
}

# A counter alone in its beat: no label and nothing else that is bright.
counter() {
    jq "$1" "$timeline" > "$film/counter.json"
    shift
    still "$film/counter.json" "$@"
}
# The counter checks use a brand kit that enters in a tenth of a second, so
# that the number stands still and in full from the third frame of its count.
jq '.motion.duration = 0.1' "$fixture/brand.json" > "$film/brand.json"

# The stat counter ends exactly on its value. The fixture counts to 128+, and
# its settled picture has the shapes of 128+ and not of the numbers beside it.
alone='.beats[1].component |= (del(.label) | .size = 160)'
counter "$alone" preview --beat 2 --still 2.9
settled=$picture
written '128+'
(( $(differ "$settled" "$picture") <= 30 )) ||
    fail "The settled counter differs from 128+ in $(differ "$settled" "$picture") thousandths of its shapes."
for other in '127+' '129+' '128'; do
    written "$other"
    (( $(differ "$settled" "$picture") >= 80 )) || fail "The settled counter cannot be told from $other."
done

same_picture() {
    local name
    for name in "$1" "$2"; do
        ffmpeg -nostdin -v error -xerror -y -i "$name" -pix_fmt rgb24 -f rawvideo "$name.rgb"
    done
    cmp -s "$1.rgb" "$2.rgb"
}

shows() {
    local found=$picture
    written "$1"
    (( $(differ "$found" "$picture") <= 30 )) ||
        fail "$2 It differs from $1 in $(differ "$found" "$picture") thousandths of its shapes."
}

# It counts over the stated time, 1.2 seconds in the fixture, which is 36
# frames. The count eases out and shows whole steps that are complete.
# Halfway, ease-out-cubic has covered 1 − 0.5³ = 0.875 of 128, which is 112.
# One frame before the end it has covered 1 − (1 ÷ 36)³ of 128, which is
# still short of 128.
[[ "$(jq '.beats[1].component | .countDuration // 1.2' "$timeline")" == 1.2 ]] || fail 'The fixture does not count for 1.2 seconds.'
counter "$alone" preview --beat 2 --still 0.6
shows '112+' 'Halfway through its count the counter does not show 112+.'
counter "$alone" preview --beat 2 --still 1.17
shows '127+' 'A frame before the end of its count the counter does not show 127+.'
counter "$alone" preview --beat 2 --still 1.2
same_picture "$picture" "$settled" || fail 'The counter is not on its value when the stated time ends.'

# Counting for longer is a timing edit of the timeline. Over 2.4 seconds the
# counter is halfway at 1.2 seconds.
counter "$alone | .beats[1].component.countDuration = 2.4" preview --beat 2 --still 1.2
shows '112+' 'Halfway through a count of 2.4 seconds the counter does not show 112+.'

# The number changes with the film frame. A still half a frame later is the
# same picture, though the count would have reached 103 from 102 by then,
# and the next frame shows the next step.
counter "$alone | .beats[1].component.countDuration = 2.4" preview --beat 2 --still 1
frame=$picture
shows '102+' 'At frame 30 of 72 the counter does not show 102+.'
counter "$alone | .beats[1].component.countDuration = 2.4" preview --beat 2 --still 1.0167
same_picture "$picture" "$frame" || fail 'The counter changed its number within one film frame.'

# Every digit keeps one width and one place. The third frame of the count
# shows 29+, and its plus sign stands on the same columns as the plus sign
# of 128+, 111+ and 888+. The last digit stays in its place too.
shapes_of() {
    counter "$1" preview --beat 2 --still "$2"
    shapes=($(measure ink "$picture" 0 1279))
    (( ${#shapes[@]} == $3 )) || fail "Expected $3 characters, found ${#shapes[@]}: ${shapes[*]}"
}
middle() {
    echo $(( (${1%-*} + ${1#*-}) / 2 ))
}
shapes_of "$alone" 2.9 4
plus=${shapes[3]}
units=$(middle "${shapes[2]}")
hundreds=$(middle "${shapes[0]}")
shapes_of "$alone" 0.1 3
[[ "${shapes[2]}" == "$plus" ]] || fail "The plus sign moved while the number grew: ${shapes[2]} against $plus."
(( $(middle "${shapes[1]}") - units >= -15 && $(middle "${shapes[1]}") - units <= 15 )) ||
    fail "The last digit moved while the number grew: $(middle "${shapes[1]}") against $units."
for digits in 111 888; do
    shapes_of "$alone | .beats[1].component.value = $digits" 2.9 4
    [[ "${shapes[3]}" == "$plus" ]] || fail "The plus sign of $digits+ is not where the plus sign of 128+ is."
    (( $(middle "${shapes[0]}") - hundreds >= -15 && $(middle "${shapes[0]}") - hundreds <= 15 )) ||
        fail "The first digit of $digits+ is not where the first digit of 128+ is."
done

# A notation writes the thousands and the decimals, and a value keeps the
# decimal places it is written with.
counter "$alone | .beats[1].component |= (.value = 1234.5 | .notation = \"1.234,5\" | del(.suffix))" preview --beat 2 --still 2.9
shows '1.234,5' 'A counter in the notation 1.234,5 does not end on 1.234,5.'
counter "$alone | .beats[1].component |= (.value = 0.25 | .prefix = \"%\" | del(.suffix))" preview --beat 2 --still 2.9
shows '%0.25' 'A counter with a prefix does not end on %0.25.'

# The label stands under the number in the muted text colour.
cp "$fixture/brand.json" "$film/brand.json"
counter '.' preview --beat 2 --still 2.9
(( $(measure count "$picture" a8b3c2) > 800 )) || fail 'The label of the counter is not drawn in the muted text colour.'
(( $(measure count "$settled" a8b3c2) == 0 )) || fail 'A counter without a label draws muted text.'

# Invalid counters are rejected before drawing with the beat's label.
reject_edit 'del(.beats[1].component.value)' 'Beat 2 (Result) component stat-counter requires setting "value"'
for value in -1 1000000000 0.1234 '"128"'; do
    reject_edit ".beats[1].component.value = $value" \
        'Beat 2 (Result) component stat-counter setting "value" must be a number from 0 to 999999999 with at most 3 decimal places'
done
for duration in 0.1 11; do
    reject_edit ".beats[1].component.countDuration = $duration" \
        'Beat 2 (Result) component stat-counter setting "countDuration" must be between 0.2 and 10'
done
reject_edit '.beats[1].component.countDuration = 3' \
    'Beat 2 (Result) component stat-counter setting "countDuration" must be shorter than the beat'
reject_edit '.beats[1].component.notation = "1,234"' \
    'Beat 2 (Result) component stat-counter setting "notation" must be one of 1234.5, 1234,5, 1,234.5, 1.234,5, 1 234,5'
reject_edit '.beats[1].component.size = 400' 'Beat 2 (Result) component stat-counter setting "size" must be between 80 and 320'
reject_edit '.beats[1].component.suffix = ""' 'Beat 2 (Result) component stat-counter setting "suffix" must be a nonempty string'
reject_edit '.beats[1].component.from = 100' 'Beat 2 (Result) component stat-counter has unknown setting "from"'
reject_edit '.beats[1].component.value = 123456789 | .beats[1].component.size = 320' 'Beat 2 (Result) component stat-counter is '

# The logo end card shows the logo file that the brand kit names. With a flat
# magenta mark of two to one in its place, a logo 300 units wide covers
# 300 × 150 pixels of the preview in that colour.
cat > "$film/logo/mark.svg" <<'SVG'
<svg xmlns="http://www.w3.org/2000/svg" width="400" height="200" viewBox="0 0 400 200">
  <rect width="400" height="200" fill="#c81e8c"/>
</svg>
SVG
jq '.beats[2].component.logoWidth = 300' "$timeline" > "$film/close.json"
still "$film/close.json" preview --beat 3 --still 2.9
close=$picture
mark=$(measure count "$close" c81e8c)
(( mark >= 43500 && mark <= 45500 )) || fail "The brand kit logo covers $mark pixels. Expected about 45000."
wide=($(measure runs "$close" row "$(( $(measure runs "$close" column 360 c81e8c | cut -d- -f1) + 75 ))" c81e8c))
[[ "${wide[*]}" == 210-509 ]] || fail "The logo spans columns ${wide[*]} and not the middle 300 of the frame."

# Under the logo it writes the call to action in the text colour and the
# supporting line in the muted text colour. Type of this size differs in a
# tenth of its shapes when it only rests on other parts of a pixel.
written 'Birlikte başlayalım' 56 center
(( $(differ "$close" "$picture") <= 130 )) ||
    fail "The end card differs from its call to action in $(differ "$close" "$picture") thousandths of its shapes."
written 'Hemen başlayalım' 56 center
(( $(differ "$close" "$picture") >= 400 )) || fail 'The call to action of the end card cannot be told from other copy.'
(( $(measure count "$close" a8b3c2) > 500 )) || fail 'The supporting line of the end card is not drawn in the muted text colour.'
jq 'del(.beats[2].component.supporting)' "$film/close.json" > "$film/bare.json"
still "$film/bare.json" preview --beat 3 --still 2.9
(( $(measure count "$picture" a8b3c2) == 0 )) || fail 'An end card without a supporting line draws muted text.'

# It enters with the brand kit's motion and then holds still for reading.
# The fixture's brand kit enters in 0.8 seconds.
still "$film/close.json" preview --beat 3 --still 0.4
same_picture "$picture" "$close" && fail 'The end card does not enter.'
still "$film/close.json" preview --beat 3 --still 0.8
same_picture "$picture" "$close" || fail 'The end card still moves after the brand kit motion has ended.'

# A beat too short to leave a second of stillness is rejected, and so are
# invalid settings.
reject_edit '.beats[2].duration = 1.5' \
    'Beat 3 (Close) component logo-end-card needs a beat of at least 1.8 seconds: 0.8 to enter and 1 to be read'
reject_edit 'del(.beats[2].component.callToAction)' 'Beat 3 (Close) component logo-end-card requires setting "callToAction"'
for width in 79 481; do
    reject_edit ".beats[2].component.logoWidth = $width" \
        'Beat 3 (Close) component logo-end-card setting "logoWidth" must be between 80 and 480'
done
reject_edit '.beats[2].component.logo = "other.svg"' 'Beat 3 (Close) component logo-end-card has unknown setting "logo"'

# The fixture turns the progress marker on for all its beats. It is a line of
# one segment for each beat across the top of the content box, which is the
# safe area here, which starts 180 down. Three segments with gaps of 8 are 202.67
# wide each. The segments up to the beat that is playing are in the accent.
cp "$fixture/brand.json" "$film/brand.json"
cp "$fixture/logo/mark.svg" "$film/logo/mark.svg"
[[ "$(jq -c '.progressMarker' "$timeline")" == '{}' ]] || fail 'The fixture does not turn the progress marker on.'
still "$timeline" preview --beat 1 --still 2
rows=$(measure runs "$picture" column 60 ff7a4d | cut -d' ' -f1)
[[ "$rows" == 180-185 ]] || fail "The progress marker covers rows $rows of the first beat, not 180-185."
lit() {
    measure runs "$picture" row "${1:-182}" ff7a4d
}
# Whether two lists of stretches agree to within two columns at every end.
about() {
    node -e '
        const [found, expected] = process.argv.slice(1).map(list => list.split(/[ -]/).filter(Boolean).map(Number));
        process.exit(found.length === expected.length && expected.every((end, at) => Math.abs(found[at] - end) <= 2) ? 0 : 1);
    ' "$1" "$2"
}
about "$(lit)" '48-250' || fail "In beat 1 the lit segments are $(lit)."
still "$timeline" preview --beat 2 --still 2
about "$(lit)" '48-250 259-461' || fail "In beat 2 the lit segments are $(lit)."
still "$timeline" preview --beat 3 --still 2
about "$(lit)" '48-250 259-461 469-671' || fail "In beat 3 the lit segments are $(lit)."

# The segment of the beat that is playing fills with the brand kit's motion
# and then holds. A quarter into 0.8 seconds, ease-out-cubic has filled
# 0.578 of its 202.67 columns.
still "$timeline" preview --beat 2 --still 0
about "$(lit)" '48-250' || fail "At the first frame of beat 2 the lit segments are $(lit)."
still "$timeline" preview --beat 2 --still 0.2
about "$(lit)" '48-250 259-375' || fail "A quarter into beat 2 the lit segments are $(lit)."
still "$timeline" preview --beat 2 --still 0.8
about "$(lit)" '48-250 259-461' || fail "When the brand kit motion ends the lit segments are $(lit)."

# The marker takes its line and one spacing unit from the content box, so the
# component of a beat sits 15 rows lower than without it, and a timeline
# without the setting has no marker.
jq 'del(.beats[0].component.title) | .beats[0].component.cards |= .[0:2]' "$timeline" > "$film/two.json"
still "$film/two.json" preview --beat 1 --still 2
with=$(measure runs "$picture" column 660 1b2430 | cut -d- -f1)
jq 'del(.progressMarker)' "$film/two.json" > "$film/unmarked.json"
still "$film/unmarked.json" preview --beat 1 --still 2
without=$(measure runs "$picture" column 660 1b2430 | cut -d- -f1)
[[ -z "$(lit)" ]] || fail 'A timeline that does not turn the progress marker on shows one.'
(( with - without == 15 )) || fail "The progress marker moved the cards by $((with - without)) rows, not 15."

# At the bottom it is the last line of the content box.
jq '.progressMarker.position = "bottom"' "$timeline" > "$film/bottom.json"
still "$film/bottom.json" preview --beat 2 --still 2
[[ -z "$(lit)" ]] || fail 'A progress marker at the bottom is drawn at the top.'
about "$(lit 828)" '48-250 259-461' || fail "At the bottom the lit segments are $(lit 828)."

# The marker is drawn once, over the finished picture, so a transition does
# not move or wipe it and it shows the incoming beat as the one playing. A
# tenth of a second into a push that takes beat 2 in from the right, the
# first segment is still in its place and one fill is under way.
jq '.beats[1].transition = {"name": "push", "duration": 0.5}' "$timeline" > "$film/pushed.json"
still "$film/pushed.json" preview --beat 2 --still 0.1
pushed=$(lit)
about "$(echo "$pushed" | cut -d' ' -f1)" '48-250' || fail "A push moved the marker: lit segments are '$pushed'."
(( $(echo "$pushed" | wc -w) <= 2 )) || fail "A push drew the marker twice or split it: lit segments are '$pushed'."
about "$(echo "$pushed" | cut -d' ' -f2)" "$(echo "$pushed" | cut -d' ' -f2 | cut -d- -f1)-$(echo "$pushed" | cut -d' ' -f2 | cut -d- -f2)" || true
(( $(echo "$pushed" | wc -w) == 2 )) || fail "During a push the incoming beat's segment is not filling: lit segments are '$pushed'."

# Invalid marker settings are rejected before drawing, and so is a marker in
# a film folder without a brand kit.
reject_edit '.progressMarker = true' 'Timeline progressMarker must be an object of settings'
reject_edit '.progressMarker.position = "left"' 'Timeline progressMarker setting "position" must be one of top, bottom'
reject_edit '.progressMarker.colour = "#ff0000"' 'Timeline progressMarker has unknown setting "colour"'
cp -R films/motion-study "$work/study"
jq '.progressMarker = {}' films/motion-study/original.json > "$work/study/marked.json"
reject 'render-film: A progress marker needs a brand kit. Missing brand.json next to the timeline' \
    ./render-film "$work/study/marked.json" preview "$rejected" --still 0

# The whole fixture renders and verifies at preview: nine seconds in which
# each beat shows its component.
cut="$work/fixture.mp4"
[[ "$(./render-film "$timeline" preview "$cut")" == "$cut" ]] || fail 'The fixture did not render a preview.'
[[ "$(ffprobe -v error -select_streams v:0 -show_entries stream=codec_name,width,height,r_frame_rate,duration,nb_frames -of csv=p=0 "$cut")" == h264,720,1280,30/1,9.000000,270 ]] ||
    fail 'The preview is not a nine-second 720 × 1280 cut.'
[[ "$(./verify-film "$timeline" preview "$cut" 2>/dev/null)" == "$cut" ]] || fail 'The preview did not verify.'
(( $(measure runs "$cut" column 660 1b2430 60 | wc -w) == 3 )) || fail 'Frame 60 of the cut does not show three cards.'

# Decoded frames show the final counter value from the end of the count,
# frame 36 of the second beat, to the end of that beat.
written '128+'
for frame in 126 150 179; do
    (( $(differ "$picture" "$cut" "$frame") <= 40 )) ||
        fail "Frame $frame of the cut differs from 128+ in $(differ "$picture" "$cut" "$frame") thousandths of its shapes."
done
(( $(differ "$picture" "$cut" 125) >= 80 )) || fail 'The cut shows the final counter value before the count ends.'

# Nothing moves between consecutive frames of the end card's hold, which
# runs from 0.8 seconds into the third beat, frame 204, to the last frame.
# A pixel has moved when its level changes by more than a quarter of the
# range from one frame to the next, which is more than the encoder changes a
# still picture at a keyframe and less than an edge that shifts by a pixel.
# The first and last frames of the hold are compared too, for a slow drift.
ffmpeg -nostdin -v error -xerror -i "$cut" -vf 'select=gte(n\,180)' -fps_mode passthrough -pix_fmt gray -f rawvideo "$work/close.gray"
moved() {
    node -e '
        const frames = require("node:fs").readFileSync(process.argv[1]);
        const size = 720 * 1280;
        const [first, last, step] = process.argv.slice(2).map(Number);
        let moved = 0;
        for (let frame = first; frame + step <= last; frame += step) {
            for (let at = frame * size; at < (frame + 1) * size; at++) {
                if (Math.abs(frames[at] - frames[at + step * size]) > 64) moved++;
            }
        }
        console.log(moved);
    ' "$work/close.gray" "$1" "$2" "${3:-1}"
}
(( $(wc -c < "$work/close.gray") == 90 * 720 * 1280 )) || fail 'The third beat of the cut is not 90 frames.'
(( $(moved 24 89) == 0 )) || fail "$(moved 24 89) pixels move between consecutive frames of the end card's hold."
(( $(moved 24 89 65) == 0 )) || fail "$(moved 24 89 65) pixels drift between the first and last frame of the end card's hold."
(( $(moved 1 23) > 1000 )) || fail 'The end card does not move while it enters.'

# Two renders decode to the same frames.
frames() {
    ffmpeg -nostdin -v error -xerror -i "$1" -map 0:v:0 -f framemd5 "$1.md5"
}
repeat="$work/repeat.mp4"
[[ "$(./render-film "$timeline" preview "$repeat")" == "$repeat" ]] || fail 'The fixture did not render twice.'
frames "$cut"
frames "$repeat"
cmp "$cut.md5" "$repeat.md5" || fail 'Two renders of the fixture decode to different frames.'

# The counter beat renders and verifies at master, where each output frame
# blends three shutter samples, and still ends on its value.
master="$work/master.mp4"
[[ "$(./render-film "$timeline" master "$master" --beat 2)" == "$master" ]] || fail 'The fixture did not render a master beat.'
[[ "$(ffprobe -v error -select_streams v:0 -show_entries stream=width,height,nb_frames -of csv=p=0 "$master")" == 1080,1920,90 ]] ||
    fail 'The master beat is not 90 frames of 1080 × 1920.'
[[ "$(./verify-film "$timeline" master "$master" --beat 2 2>/dev/null)" == "$master" ]] || fail 'The master beat did not verify.'
jq --arg copy '128+' '.beats |= [.[0] | .component = {name: "headline", title: $copy, titleSize: 160}]' \
    "$fixture/headline.json" > "$film/written.json"
still "$film/written.json" master --beat 1 --still 1.9
for frame in 36 89; do
    (( $(differ "$picture" "$master" "$frame") <= 40 )) ||
        fail "Frame $frame of the master beat differs from 128+ in $(differ "$picture" "$master" "$frame") thousandths of its shapes."
done
