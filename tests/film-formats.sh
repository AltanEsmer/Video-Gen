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

stream() {
    ffprobe -v error -select_streams v:0 -show_entries stream=codec_name,width,height,r_frame_rate,nb_frames -of csv=p=0 "$1"
}

# The fixture renders and verifies as a cut in every format: the whole
# timeline at preview and one beat at master. A settled frame decoded from
# the cut keeps its type inside the safe area.
while read -r format width height master_width master_height left top right bottom; do
    name=${format/:/x}
    cut="$work/$name.mp4"
    [[ "$(./render-film "$timeline" preview "$cut" --format "$format")" == "$cut" ]] ||
        fail "The fixture did not render a $format preview."
    [[ "$(stream "$cut")" == "h264,$width,$height,30/1,60" ]] ||
        fail "The $format preview is $(stream "$cut"), not 60 frames of $width × $height."
    [[ "$(./verify-film "$timeline" preview "$cut" --format "$format" 2>/dev/null)" == "$cut" ]] ||
        fail "The $format preview did not verify."
    ffmpeg -nostdin -v error -xerror -i "$cut" -vf "select='eq(n,57)'" -frames:v 1 "$work/$name-frame.png"
    box=$(bright_box "$work/$name-frame.png" "$width" 48)
    inside "$box" "$left" "$top" "$right" "$bottom" ||
        fail "The $format preview cut draws type at $box, outside the safe area $left $top $right $bottom."

    master="$work/$name-master.mp4"
    [[ "$(./render-film "$timeline" master "$master" --format "$format" --beat 2)" == "$master" ]] ||
        fail "The fixture did not render a $format master beat."
    [[ "$(stream "$master")" == "h264,$master_width,$master_height,30/1,30" ]] ||
        fail "The $format master beat is $(stream "$master"), not 30 frames of $master_width × $master_height."
    [[ "$(./verify-film "$timeline" master "$master" --format "$format" --beat 2 2>/dev/null)" == "$master" ]] ||
        fail "The $format master beat did not verify."
    ffmpeg -nostdin -v error -xerror -i "$master" -vf "select='eq(n,27)'" -frames:v 1 "$work/$name-master-frame.png"
    box=$(bright_box "$work/$name-master-frame.png" "$master_width" 48)
    inside "$box" $((left * 3 / 2)) $((top * 3 / 2)) $((right * 3 / 2)) $((bottom * 3 / 2)) ||
        fail "The $format master cut draws type at $box, outside the safe area."
done <<< "$formats"

# Without the option a film renders in the first format it declares. The
# fixture declares 9:16 first, so the plain command gives the 9:16 picture.
still plain "$timeline" preview --beat 1 --still 0.9
cmp -s "$work/plain.png" "$work/9x16.png" || fail 'Without --format the fixture did not render its first declared format.'
[[ "$(./verify-film "$timeline" preview "$work/9x16.mp4" 2>/dev/null)" == "$work/9x16.mp4" ]] ||
    fail 'Without --format the 9:16 preview did not verify.'
film="$work/film"
cp -R "$fixture" "$film"
jq '.films["kit-fixture"].formats = ["1:1", "9:16"]' "$fixture/film.json" > "$film/film.json"
still square-first "$film/formats.json" preview --beat 1 --still 0.9
cmp -s "$work/square-first.png" "$work/1x1.png" || fail 'A film that declares 1:1 first did not render 1:1 without --format.'
[[ "$(./verify-film "$film/formats.json" preview "$work/1x1.mp4" 2>/dev/null)" == "$work/1x1.mp4" ]] ||
    fail 'A film that declares 1:1 first did not verify its 1:1 preview without --format.'
cmp -s "$timeline" "$film/formats.json" || fail 'Changing the declared formats changed the timeline.'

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

# Verification checks the stream size for the chosen format and profile, so
# a file of the wrong shape fails.
reject 'verify-film: Expected 720 × 720 preview picture, got 720 × 1280' \
    ./verify-film "$timeline" preview "$work/9x16.mp4" --format 1:1
reject 'verify-film: Expected 720 × 1280 preview picture, got 1280 × 720' \
    ./verify-film "$timeline" preview "$work/16x9.mp4"
reject 'verify-film: Expected 720 × 900 preview picture, got 720 × 720' \
    ./verify-film "$timeline" preview "$work/1x1.mp4" --format 4:5
reject 'verify-film: Expected 1920 × 1080 master picture, got 1280 × 720' \
    ./verify-film "$timeline" master "$work/16x9.mp4" --format 16:9
reject 'verify-film: Expected 720 × 720 preview picture, got 720 × 1280' \
    ./verify-film "$film/formats.json" preview "$work/9x16.mp4"

# A format the film does not support is rejected before drawing, and so is
# a format that does not exist. Nothing is published.
rejected="$work/rejected.png"
reject_render() {
    local diagnostic=$1
    shift
    reject "render-film: $diagnostic" ./render-film "$@" preview "$rejected" --still 0
    [[ ! -e "$rejected" ]] || fail "A rejected render published $rejected."
}
reject_render 'Film "kit-fixture" does not support format 4:5. It supports 1:1, 9:16' "$film/formats.json" --format 4:5
reject_render 'Unknown format: 3:2. Formats: 9:16, 4:5, 1:1, 16:9' "$film/formats.json" --format 3:2
reject_render 'Unknown format: square. Formats: 9:16, 4:5, 1:1, 16:9' "$film/formats.json" --format square
reject 'verify-film: Film "kit-fixture" does not support format 4:5. It supports 1:1, 9:16' \
    ./verify-film "$film/formats.json" preview "$work/4x5.mp4" --format 4:5
rejected_cut="$work/rejected.mp4"
reject 'render-film: Film "kit-fixture" does not support format 16:9. It supports 1:1, 9:16' \
    ./render-film "$film/formats.json" preview "$rejected_cut" --format 16:9
[[ ! -e "$rejected_cut" ]] || fail 'A cut in an unsupported format was published.'
[[ -z "$(find "$work" -name '.video-gen-*')" ]] || fail 'A rejected format left a staging folder.'

# A film that declares no formats supports 9:16 only, with or without the option.
jq 'del(.films["kit-fixture"].formats)' "$fixture/film.json" > "$film/film.json"
still undeclared "$film/formats.json" preview --beat 1 --still 0.9
cmp -s "$work/undeclared.png" "$work/9x16.png" || fail 'A film that declares no formats did not render 9:16.'
still undeclared-named "$film/formats.json" preview --format 9:16 --beat 1 --still 0.9
cmp -s "$work/undeclared-named.png" "$work/9x16.png" || fail 'A film that declares no formats did not render 9:16 by name.'
for format in 4:5 1:1 16:9; do
    reject_render "Film \"kit-fixture\" does not support format $format. It supports 9:16" "$film/formats.json" --format "$format"
done
reject_render 'Film "motion-study" does not support format 16:9. It supports 9:16' films/motion-study/original.json --format 16:9

# The formats a manifest declares must be a list of known formats, each once.
reject_formats() {
    jq ".films[\"kit-fixture\"].formats = $1" "$fixture/film.json" > "$film/film.json"
    reject_render "film.json film \"kit-fixture\" formats $2" "$film/formats.json"
}
for declared in '[]' '"4:5"' '{"4:5": true}' null; do
    reject_formats "$declared" 'must list one or more of 9:16, 4:5, 1:1, 16:9'
done
reject_formats '["9:16", "3:2"]' 'names unknown format "3:2". Formats: 9:16, 4:5, 1:1, 16:9'
reject_formats '["9:16", 45]' 'names unknown format 45. Formats: 9:16, 4:5, 1:1, 16:9'
reject_formats '["4:5", "9:16", "4:5"]' 'names 4:5 twice'
jq '.films["kit-fixture"].formats = []' "$fixture/film.json" > "$film/film.json"
reject 'verify-film: film.json film "kit-fixture" formats must list one or more of 9:16, 4:5, 1:1, 16:9' \
    ./verify-film "$film/formats.json" preview "$work/9x16.mp4"
cp "$fixture/film.json" "$film/film.json"

# A film with its own scene module declares the formats it was built for.
# Its scene receives the format's name, frame and safe area. This one paints
# the safe area white on black and marks the top left corner red for 16:9
# and blue for 1:1.
probe="$work/shape-probe"
mkdir "$probe"
cat > "$probe/scene.mjs" <<'JS'
export async function createFilm({ width, height, format, frame, safeArea }) {
  const canvas = document.createElement('canvas');
  canvas.width = width;
  canvas.height = height;
  const context = canvas.getContext('2d', { alpha: false });
  const scale = width / frame.width;
  if (height / frame.height !== scale) throw new Error('The picture does not have the shape of the frame');
  function draw() {
    context.fillStyle = '#000000';
    context.fillRect(0, 0, width, height);
    context.fillStyle = '#ffffff';
    context.fillRect(
      safeArea.left * scale, safeArea.top * scale,
      (frame.width - safeArea.left - safeArea.right) * scale,
      (frame.height - safeArea.top - safeArea.bottom) * scale,
    );
    context.fillStyle = { '16:9': '#600000', '1:1': '#000060' }[format] ?? '#006000';
    context.fillRect(0, 0, 8 * scale, 8 * scale);
  }
  return { canvas, draw };
}
JS
cat > "$probe/film.json" <<'JSON'
{
  "films": {
    "shape-probe": { "scene": "scene.mjs", "formats": ["16:9", "1:1"] }
  }
}
JSON
cp "$probe/film.json" "$work/probe-manifest.json"
printf '{"assets": []}\n' > "$probe/credits.json"
printf '{"film": "shape-probe", "beats": [{"title": "Hold", "duration": 1}]}\n' > "$probe/hold.json"

still probe "$probe/hold.json" preview --still 0
[[ "$(size "$work/probe.png")" == 1280,720 ]] || fail "A film built for 16:9 first rendered $(size "$work/probe.png") without --format."
[[ "$(bright_box "$work/probe.png" 1280)" == '64 72 1216 612' ]] ||
    fail "A scene module was given the 16:9 safe area $(bright_box "$work/probe.png" 1280). Expected 64 72 1216 612."
[[ "$(pixel "$work/probe.png" 3 3)" == 600000 ]] || fail 'A scene module was not told that its format is 16:9.'
still probe-master "$probe/hold.json" master --still 0
[[ "$(size "$work/probe-master.png")" == 1920,1080 ]] || fail "The 16:9 master still is $(size "$work/probe-master.png")."
[[ "$(bright_box "$work/probe-master.png" 1920)" == '96 108 1824 918' ]] ||
    fail "At master a scene module painted the 16:9 safe area at $(bright_box "$work/probe-master.png" 1920). Expected 96 108 1824 918."
still probe-square "$probe/hold.json" preview --format 1:1 --still 0
[[ "$(size "$work/probe-square.png")" == 720,720 ]] || fail "The 1:1 still of a film's own scene is $(size "$work/probe-square.png")."
[[ "$(bright_box "$work/probe-square.png" 720)" == '44 44 676 676' ]] ||
    fail "A scene module was given the 1:1 safe area $(bright_box "$work/probe-square.png" 720). Expected 44 44 676 676."
[[ "$(pixel "$work/probe-square.png" 3 3)" == 000060 ]] || fail 'A scene module was not told that its format is 1:1.'
reject_render 'Film "shape-probe" does not support format 9:16. It supports 16:9, 1:1' "$probe/hold.json" --format 9:16

# Its cut verifies in the format it was rendered in and in no other.
probe_cut="$work/probe.mp4"
[[ "$(./render-film "$probe/hold.json" preview "$probe_cut")" == "$probe_cut" ]] || fail 'A film built for 16:9 did not render a cut.'
[[ "$(stream "$probe_cut")" == h264,1280,720,30/1,30 ]] || fail "The cut of a film built for 16:9 is $(stream "$probe_cut")."
[[ "$(./verify-film "$probe/hold.json" preview "$probe_cut" 2>/dev/null)" == "$probe_cut" ]] || fail 'The 16:9 cut did not verify.'
reject 'verify-film: Expected 720 × 720 preview picture, got 1280 × 720' \
    ./verify-film "$probe/hold.json" preview "$probe_cut" --format 1:1

# A film overrides the safe area of each format it supports on its own.
jq '.films["shape-probe"].safeArea = {"16:9": {bottom: 0, left: 200}}' "$work/probe-manifest.json" > "$probe/film.json"
still probe-override "$probe/hold.json" preview --still 0
[[ "$(bright_box "$work/probe-override.png" 1280)" == '200 72 1216 720' ]] ||
    fail "A 16:9 override gave the safe area $(bright_box "$work/probe-override.png" 1280). Expected 200 72 1216 720."
still probe-square-kept "$probe/hold.json" preview --format 1:1 --still 0
cmp -s "$work/probe-square-kept.png" "$work/probe-square.png" || fail 'A 16:9 safe-area override changed the 1:1 picture.'
jq '.films["shape-probe"].safeArea = {"16:9": {top: 612}}' "$work/probe-manifest.json" > "$probe/film.json"
reject_render 'film.json film "shape-probe" safeArea 16:9 leaves no room inside the 1280 × 720 frame' "$probe/hold.json"
jq '.films["shape-probe"].safeArea = {"1:1": {left: 676}}' "$work/probe-manifest.json" > "$probe/film.json"
reject_render 'film.json film "shape-probe" safeArea 1:1 leaves no room inside the 720 × 720 frame' "$probe/hold.json"
cp "$work/probe-manifest.json" "$probe/film.json"

# Safe-area guides follow the format. The line runs just outside the safe
# area and the picture inside it is left as drawn.
still guided "$timeline" preview --format 16:9 --beat 1 --still 0.9 --guides
[[ "$(size "$work/guided.png")" == 1280,720 ]] || fail "The guided 16:9 still is $(size "$work/guided.png")."
for at in '640 71' '640 612' '63 360' '1216 360'; do
    read -r x y <<< "$at"
    [[ "$(pixel "$work/guided.png" "$x" "$y")" == ff00ff ]] ||
        fail "The 16:9 guide line is missing at $x, $y: found $(pixel "$work/guided.png" "$x" "$y")."
done
for name in 16x9 guided; do
    ffmpeg -nostdin -v error -xerror -y -i "$work/$name.png" -vf 'crop=1152:540:64:72,format=rgb24' -f rawvideo "$work/$name-inside.rgb"
done
cmp -s "$work/16x9-inside.rgb" "$work/guided-inside.rgb" || fail 'The guides changed the 16:9 picture inside the safe area.'

# Contact sheets scale to the shape of the cut. A one-frame white cut gives a
# sheet with one thumbnail, the only part of the sheet that is pure white.
# The thumbnail keeps the cut's shape and its longer side is always 456.
while read -r format width height master_width master_height _; do
    name=${format/:/x}
    for picture in "$width $height preview" "$master_width $master_height master"; do
        read -r cut_width cut_height profile <<< "$picture"
        white="$work/white-$name-$profile.mp4"
        ffmpeg -nostdin -v error -f lavfi -i "color=c=white:s=${cut_width}x${cut_height}:r=30" -frames:v 1 -c:v libx264 -pix_fmt yuv420p "$white"
        sheet="$work/white-$name-$profile.png"
        [[ "$(./contact-sheet "$white" "$sheet")" == "$sheet" ]] || fail "No contact sheet for a $format $profile cut."
        sheet_width=$(size "$sheet" | cut -d, -f1)
        read -r box_left box_top box_right box_bottom <<< "$(bright_box "$sheet" "$sheet_width" 250)"
        thumb_width=$((box_right - box_left))
        thumb_height=$((box_bottom - box_top))
        if (( width > height )); then long=$thumb_width short=$thumb_height; else long=$thumb_height short=$thumb_width; fi
        want=$(( 456 * (width < height ? width : height) / (width > height ? width : height) ))
        (( long == 456 && short >= want && short <= want + 1 )) ||
            fail "The thumbnail of a $format $profile cut is $thumb_width × $thumb_height. Expected the cut's shape with a longer side of 456."
        (( box_left >= 20 && box_right <= sheet_width - 20 )) ||
            fail "The thumbnail of a $format $profile cut runs from $box_left to $box_right on a sheet $sheet_width wide."
    done
done <<< "$formats"

# An overview of a landscape cut has four thumbnails in a row, 12 apart, and
# the sheet is wide enough to hold them. A motion sheet has three.
ffmpeg -nostdin -v error -f lavfi -i 'color=c=white:s=1280x720:r=30:d=1' -c:v libx264 -pix_fmt yuv420p "$work/white-wide.mp4"
[[ "$(./contact-sheet "$work/white-wide.mp4" "$work/white-wide.png")" == "$work/white-wide.png" ]] ||
    fail 'No overview sheet for a landscape cut.'
sheet_width=$(size "$work/white-wide.png" | cut -d, -f1)
read -r box_left _ box_right _ <<< "$(bright_box "$work/white-wide.png" "$sheet_width" 250)"
(( box_right - box_left == 4 * 456 + 3 * 12 && box_left >= 20 && box_right <= sheet_width - 20 )) ||
    fail "The thumbnails of a landscape overview run from $box_left to $box_right on a sheet $sheet_width wide."
[[ "$(./contact-sheet "$work/white-wide.mp4" "$work/white-wide-cue.png" --cue 15)" == "$work/white-wide-cue.png" ]] ||
    fail 'No motion sheet for a landscape cut.'
sheet_width=$(size "$work/white-wide-cue.png" | cut -d, -f1)
read -r box_left _ box_right _ <<< "$(bright_box "$work/white-wide-cue.png" "$sheet_width" 250)"
(( box_right - box_left == 3 * 456 + 2 * 12 && box_left >= 20 && box_right <= sheet_width - 20 )) ||
    fail "The thumbnails of a landscape motion sheet run from $box_left to $box_right on a sheet $sheet_width wide."

# The fixture's own cuts give a sheet in every format.
for name in 9x16 4x5 1x1 16x9; do
    sheet="$work/$name-sheet.png"
    [[ "$(./contact-sheet "$work/$name.mp4" "$sheet")" == "$sheet" ]] || fail "No contact sheet for the fixture's $name cut."
    ffmpeg -nostdin -v error -xerror -i "$sheet" -f null - || fail "The contact sheet of the fixture's $name cut does not decode."
done

# Every film in the repository that is drawn by its own scene module declares
# the formats it was built for, and renders in no other.
while read -r manifest; do
    undeclared=$(jq -r '.films | to_entries[] | select((.value.scene | startswith("kit:") | not) and (.value | has("formats") | not)) | .key' "$manifest")
    [[ -z "$undeclared" ]] || fail "$manifest: a film with its own scene module declares no formats: $undeclared"
done < <(git ls-files 'films/*/film.json')
reject_render 'Film "esmer-market-cut" does not support format 16:9. It supports 9:16' films/esmer-market/cut-v2.json --format 16:9
reject_render 'Film "esmer-market" does not support format 1:1. It supports 9:16' films/esmer-market/end-card.json --format 1:1
