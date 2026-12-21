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
# the 9:16 safe area and two spacing units of 24 from each side of the frame:
# columns 48 to 671 and rows 180 to 831 of the preview.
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
(( left >= 48 && right <= 671 && top >= 180 && bottom <= 831 )) ||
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
(( left >= 48 && right <= 671 && top >= 180 && bottom <= 831 )) ||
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

# The title gives way when the stack is taller than the box. Three 160-unit
# lines of title are about 560 rows high, and with a label and three lines of
# supporting copy this headline would take about 780 of the box's 652 rows.
edit short '.beats |= [.[0] | .component.titleSize = 160 | .component.title = "Kısa net açık" |
    .component.supporting = "Destek satırı üç satır tutar ve başlık ona yer açmak için küçülür, kutunun dışına taşmaz."]'
still short "$film/short.json" preview --beat 1 --still 1.5
read -r left top right bottom <<< "$(ink short)"
(( left >= 48 && right <= 671 && top >= 180 && bottom <= 831 )) ||
    fail "A tall headline draws in columns $left to $right and rows $top to $bottom, outside its box."
read -r left top right bottom <<< "$(ink short "$muted")"
(( bottom - top >= 550 )) || fail "The tall headline's label and supporting line are $((bottom - top)) rows apart. Its title was reduced more than the box needs."

# Copy that cannot fit at its minimum size stops the command before the first
# frame, with the beat and the line. Nothing is published.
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

reject_edit '.beats[1].component.title = "Çekoslovakyalılaştıramadıklarımızdanmışsınız"' \
    'Beat 2 (Long word) title "Çekoslovakyalılaştıramadıklarımızdanmışsınız" is too long for its place. It does not fit at the minimum size of 53'
reject_edit '.beats[0].component.title += " ve her gün yeniden, hiç durmadan, aynı özenle kuruyoruz"' \
    'Beat 1 (Long title) title "Işığı, gölgeyi ve şehrin sesini aynı karede buluşturuyoruz ve her gün yeniden, hiç durmadan, aynı özenle kuruyoruz" is too long for its place. It does not fit at the minimum size of 53'
reject_edit '.beats[1].component.titleSize = 150' \
    'Beat 2 (Long word) title "Sürdürülebilirliğimiz" is too long for its place. It does not fit at the minimum size of 90'
reject_edit '.beats[0].component.label = "DİJİTAL ÜRÜN TASARIMI, YAZILIM GELİŞTİRME VE MARKA STÜDYOSU"' \
    'Beat 1 (Long title) label "DİJİTAL ÜRÜN TASARIMI, YAZILIM GELİŞTİRME VE MARKA STÜDYOSU" is too long for its place. It does not fit at the minimum size of 22'
reject_edit '.beats[2].component.supporting = ([range(12)] | map("Bu satır kutusuna sığmayacak kadar uzun.") | join(" "))' \
    'Beat 3 (Turkish letters) supporting "Bu satır kutusuna sığmayacak kadar uzun. Bu satır'

# When the label or the supporting line takes so much of the box that the
# title has no room, the error names that part and says the title was left
# without room. At 16:9 the box is 540 high.
edit rejected '.beats[0].component.titleSize = 160 | .beats[0].component.supporting = ([range(3)] | map("Bu satır kutusuna sığmayacak kadar uzun.") | join(" "))'
for diagnostic in 'render-film: Beat 1 (Long title) supporting "Bu satır kutusuna sığmayacak kadar uzun.' \
    'is too long for its place. It leaves the title no room at the title'"'"'s minimum size of 96'; do
    reject "$diagnostic" ./render-film "$film/rejected.json" preview "$rejected" --still 0 --format 16:9
done

# A whole cut is refused in the same way, and leaves nothing beside its output path.
edit rejected '.beats[2].component.title = "Çekoslovakyalılaştıramadıklarımızdanmışsınız"'
mkdir "$work/cut"
reject 'render-film: Beat 3 (Turkish letters) title "Çekoslovakyalılaştıramadıklarımızdanmışsınız" is too long for its place' \
    ./render-film "$film/rejected.json" preview "$work/cut/cut.mp4"
[[ -z "$(ls -A "$work/cut")" ]] || fail "A rejected cut left files behind: $(ls -A "$work/cut")"

# A character with no glyph in the brand kit's fonts stops the command in the
# same way, with the beat and the character. No other font stands in for it.
reject_edit '.beats[0].component.title = "Fikirden → yayına"' \
    'Beat 1 (Long title) title "Fikirden → yayına" uses "→" (U+2192), which has no glyph in the brand kit'"'"'s fonts'
reject_edit '.beats[1].component.supporting = "Çekim bitti 🎬"' \
    'Beat 2 (Long word) supporting "Çekim bitti 🎬" uses "🎬" (U+1F3AC), which has no glyph in the brand kit'"'"'s fonts'
reject_edit '.beats[2].component.label = "映画"' \
    'Beat 3 (Turkish letters) label "映画" uses "映" (U+6620), which has no glyph in the brand kit'"'"'s fonts'
edit rejected '.beats[2].component.title = "A → B"'
reject 'render-film: Beat 3 (Turkish letters) title "A → B" uses "→" (U+2192)' \
    ./render-film "$film/rejected.json" preview "$work/cut/cut.mp4"
[[ -z "$(ls -A "$work/cut")" ]] || fail "A rejected cut left files behind: $(ls -A "$work/cut")"

# ğ, ş, İ and ı are drawn as four letters with the marks that tell them apart.
# For each run of columns that holds title pixels, the letter's top and bottom
# rows and whether a gap of empty rows separates a mark from its body.
letters() {
    ffmpeg -nostdin -v error -xerror -i "$work/$1.png" -pix_fmt rgb24 -f rawvideo - | node -e '
        const width = Number(process.argv[1]);
        const want = process.argv[2].match(/[0-9a-f]{2}/g).map(pair => parseInt(pair, 16));
        const chunks = [];
        process.stdin.on("data", chunk => chunks.push(chunk)).on("end", () => {
            const pixels = Buffer.concat(chunks);
            const height = pixels.length / 3 / width;
            const inked = (x, y) => want.every((level, channel) => Math.abs(pixels[(y * width + x) * 3 + channel] - level) <= 3);
            const rowsOf = x => [...Array(height).keys()].filter(y => inked(x, y));
            let run = null;
            for (let x = 0; x <= width; x++) {
                const rows = x < width ? rowsOf(x) : [];
                if (rows.length) {
                    run ??= new Set();
                    rows.forEach(y => run.add(y));
                } else if (run) {
                    const sorted = [...run].sort((a, b) => a - b);
                    const gap = sorted.some((y, at) => at > 0 && y - sorted[at - 1] > 2);
                    console.log(sorted[0], sorted.at(-1), gap ? "gap" : "solid");
                    run = null;
                }
            }
        });
    ' "$2" "$title"
}

check_letters() {
    local shapes
    shapes=$(letters "$1" "$2")
    [[ "$(wc -l <<< "$shapes" | tr -d ' ')" == 4 ]] || fail "Expected four letters in $1, measured: $shapes"
    {
        read -r g_top g_bottom g_mark
        read -r s_top s_bottom s_mark
        read -r I_top I_bottom I_mark
        read -r i_top i_bottom i_mark
    } <<< "$shapes"
    local unit=$(( i_bottom - i_top ))
    [[ "$i_mark" == solid ]] || fail "ı is drawn with a dot in $1."
    [[ "$I_mark" == gap ]] && (( I_top < i_top - unit / 3 && I_bottom - i_bottom >= -2 && I_bottom - i_bottom <= 2 )) ||
        fail "İ is not a capital with a dot standing on the baseline in $1: rows $I_top to $I_bottom ($I_mark), ı rows $i_top to $i_bottom."
    [[ "$g_mark" == gap ]] && (( g_top < i_top - unit / 8 && g_bottom > i_bottom + unit / 8 )) ||
        fail "ğ is not a g with a breve in $1: rows $g_top to $g_bottom ($g_mark), ı rows $i_top to $i_bottom."
    (( s_top - i_top >= -unit / 8 && s_top - i_top <= unit / 8 && s_bottom > i_bottom + unit / 8 )) ||
        fail "ş is not an s with a cedilla in $1: rows $s_top to $s_bottom, ı rows $i_top to $i_bottom."
}

still turkish "$timeline" preview --beat 3 --still 1.5
check_letters turkish 720

# Each of them comes from a font file of the brand kit. Without the file that
# holds it, the same copy is refused instead of being drawn from another font.
edit letters '.beats |= [.[2]]'
jq '.fonts[0].files = ["fonts/noto-sans-latin.woff2"]' "$fixture/brand.json" > "$film/brand.json"
for letter in 'ğ U+011F' 'ş U+015F' 'İ U+0130'; do
    edit one ".beats |= [.[2] | .component.title = \"${letter% *}\"]"
    reject "render-film: Beat 1 (Turkish letters) title \"${letter% *}\" uses \"${letter% *}\" (${letter#* }), which has no glyph in the brand kit's fonts" \
        ./render-film "$film/one.json" preview "$rejected" --still 0
done
jq '.fonts[0].files = ["fonts/noto-sans-latin-ext.woff2"]' "$fixture/brand.json" > "$film/brand.json"
reject 'render-film: Beat 1 (Turkish letters) title "ğ ş İ ı" uses "ı" (U+0131), which has no glyph in the brand kit'"'"'s fonts' \
    ./render-film "$film/letters.json" preview "$rejected" --still 0
[[ ! -e "$rejected" ]] || fail "A rejected render published $rejected."
cp "$fixture/brand.json" "$film/brand.json"

# A WOFF 1 font is read like the other formats. This one is built here: a
# character map of three ranges in a bare TrueType wrapper, stored in a WOFF
# file with its table compressed, and again with it stored as it is.
cat > "$work/woff.mjs" <<'JS'
import { writeFileSync } from 'node:fs';
import { deflateSync } from 'node:zlib';
import { readGlyphRanges } from '/ROOT/harness/glyphs.mjs';

const ranges = [[0x20, 0x7e], [0x11e, 0x11f], [0x130, 0x131]];
const u16 = (...values) => Buffer.from(values.flatMap(value => [value >> 8, value & 255]));
const u32 = value => Buffer.from([value >>> 24, (value >> 16) & 255, (value >> 8) & 255, value & 255]);
const segments = [...ranges, [0xffff, 0xffff]];
const count = segments.length;
const subtable = Buffer.concat([
  u16(4, 16 + count * 8, 0, count * 2, 0, 0, 0),
  u16(...segments.map(([, end]) => end)), u16(0),
  u16(...segments.map(([start]) => start)),
  u16(...segments.map(([start]) => (1 - start) & 0xffff)),
  u16(...segments.map(() => 0)),
]);
const cmap = Buffer.concat([u16(0, 1, 3, 1), u32(12), subtable]);
const padded = Buffer.concat([cmap, Buffer.alloc((4 - (cmap.length % 4)) % 4)]);


// A WOFF file of one table, which is deflated when that makes it smaller.
function woff(table, deflated) {
  const stored = deflated ? deflateSync(table) : table;
  if (deflated && stored.length >= table.length) throw new Error('The table does not compress');
  const padding = Buffer.alloc((4 - (stored.length % 4)) % 4);
  const header = Buffer.concat([
    Buffer.from('wOFF'), u32(0x00010000), u32(44 + 20 + stored.length + padding.length), u16(1, 0),
    u32(12 + 16 + table.length), u16(1, 0), u32(0), u32(0), u32(0), u32(0), u32(0),
  ]);
  const entry = Buffer.concat([Buffer.from('cmap'), u32(64), u32(stored.length), u32(table.length), u32(0)]);
  return Buffer.concat([header, entry, stored, padding]);
}

for (const [name, table, deflated] of [['compressed', Buffer.concat([cmap, Buffer.alloc(400)]), true], ['stored', padded, false]]) {
  const file = `${process.argv[2]}/${name}.woff`;
  writeFileSync(file, woff(table, deflated));
  const found = JSON.stringify(await readGlyphRanges(file));
  if (found !== JSON.stringify(ranges)) {
    console.error(`The ${name} WOFF file reads as ${found}, not ${JSON.stringify(ranges)}.`);
    process.exit(1);
  }
}
JS
sed -i.bak "s|/ROOT|$PWD|" "$work/woff.mjs"
node "$work/woff.mjs" "$work" || fail 'A WOFF 1 font is not read for its glyphs.'

# Copy typed as a letter followed by its combining mark is the same copy.
same_picture() {
    local name
    for name in "$1" "$2"; do
        ffmpeg -nostdin -v error -xerror -y -i "$work/$name.png" -pix_fmt rgb24 -f rawvideo "$work/$name.rgb"
    done
    cmp -s "$work/$1.rgb" "$work/$2.rgb"
}
edit combining '.beats[2].component.title = "ğ ş İ ı"'
still combining "$film/combining.json" preview --beat 3 --still 1.5
same_picture turkish combining || fail 'Letters typed with combining marks are not drawn as ğ, ş and İ.'

# The master fits copy as the preview does and draws it with more pixels: the
# long word keeps its place in the frame, one and a half times larger.
read -r left top right bottom <<< "$(ink word "$title")"
still word-master "$timeline" master --beat 2 --still 1.5
read -r master_left master_top master_right master_bottom <<< "$(ink word-master "$title")"
(( master_left > 72 && master_right < 1007 )) ||
    fail "At master the long word spans columns $master_left to $master_right. Its box is columns 72 to 1007."
for edge in left top right bottom; do
    preview_edge=$edge
    master_edge=master_$edge
    (( ${!master_edge} * 2 - ${!preview_edge} * 3 >= -6 && ${!master_edge} * 2 - ${!preview_edge} * 3 <= 6 )) ||
        fail "The long word's $edge edge is at ${!preview_edge} in the preview and ${!master_edge} in the master."
done
still turkish-master "$timeline" master --beat 3 --still 1.5
check_letters turkish-master 1080

# The whole fixture renders and verifies at preview.
cut="$work/fit-copy.mp4"
[[ "$(./render-film "$timeline" preview "$cut")" == "$cut" ]] || fail 'The fit-copy fixture did not render a preview.'
[[ "$(ffprobe -v error -select_streams v:0 -show_entries stream=codec_name,width,height,r_frame_rate,nb_frames -of csv=p=0 "$cut")" == h264,720,1280,30/1,180 ]] ||
    fail 'The preview is not a six-second 720 × 1280 cut.'
[[ "$(./verify-film "$timeline" preview "$cut" 2>/dev/null)" == "$cut" ]] || fail 'The preview did not verify.'
