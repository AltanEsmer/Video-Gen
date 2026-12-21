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

# A scene module of a film's own receives the safe area in its settings. This
# one paints the safe area white on black, so a decoded still shows the insets.
# The 9:16 frame is 720 × 1280 and its safe area leaves 180 at the top, 448 at
# the bottom and 44 at each side.
probe="$work/safe-probe"
mkdir "$probe"
cat > "$probe/scene.mjs" <<'JS'
export async function createFilm({ width, height, frame, safeArea }) {
  const canvas = document.createElement('canvas');
  canvas.width = width;
  canvas.height = height;
  const context = canvas.getContext('2d', { alpha: false });
  const scale = width / frame.width;
  function draw() {
    context.fillStyle = '#000000';
    context.fillRect(0, 0, width, height);
    context.fillStyle = '#ffffff';
    context.fillRect(
      safeArea.left * scale, safeArea.top * scale,
      (frame.width - safeArea.left - safeArea.right) * scale,
      (frame.height - safeArea.top - safeArea.bottom) * scale,
    );
  }
  return { canvas, draw };
}
JS
cat > "$probe/film.json" <<'JSON'
{
  "films": {
    "safe-probe": { "scene": "scene.mjs" }
  }
}
JSON
cp "$probe/film.json" "$work/probe-manifest.json"
printf '{"assets": []}\n' > "$probe/credits.json"
printf '{"film": "safe-probe", "beats": [{"title": "Hold", "duration": 1}]}\n' > "$probe/hold.json"

still probe "$probe/hold.json" preview --still 0
[[ "$(bright_box "$work/probe.png" 720)" == '44 180 676 832' ]] ||
    fail "A scene module was given the safe area $(bright_box "$work/probe.png" 720). Expected 44 180 676 832."
still probe-master "$probe/hold.json" master --still 0
[[ "$(bright_box "$work/probe-master.png" 1080)" == '66 270 1014 1248' ]] ||
    fail "At master a scene module painted the safe area at $(bright_box "$work/probe-master.png" 1080). Expected 66 270 1014 1248."

# A film can override the safe area in its manifest, one inset at a time. The
# insets it leaves out keep the format's values.
jq '.films["safe-probe"].safeArea = {"9:16": {top: 100, bottom: 320.5}}' "$work/probe-manifest.json" > "$probe/film.json"
still probe-override "$probe/hold.json" preview --still 0
[[ "$(bright_box "$work/probe-override.png" 720 250)" == '44 100 676 959' ]] ||
    fail "A manifest override gave the safe area $(bright_box "$work/probe-override.png" 720 250). Expected 44 100 676 959."
jq '.films["safe-probe"].safeArea = {"9:16": {top: 0, right: 0, bottom: 0, left: 0}}' "$work/probe-manifest.json" > "$probe/film.json"
still probe-open "$probe/hold.json" preview --still 0
[[ "$(bright_box "$work/probe-open.png" 720)" == '0 0 720 1280' ]] ||
    fail 'A film could not clear its safe-area insets.'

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

# A safe area that cannot be used is rejected before drawing and names the film.
rejected="$work/rejected.png"
reject_safe_area() {
    jq ".films[\"safe-probe\"].safeArea = $1" "$work/probe-manifest.json" > "$probe/film.json"
    reject "render-film: film.json film \"safe-probe\" safeArea $2" ./render-film "$probe/hold.json" preview "$rejected" --still 0
    [[ ! -e "$rejected" ]] || fail "A rejected render published $rejected."
}
reject_safe_area '{top: 100}' 'names unknown format "top". Formats: 9:16'
reject_safe_area '{"3:2": {top: 100}}' 'names unknown format "3:2". Formats: 9:16'
reject_safe_area '[100, 44, 320, 44]' 'must map formats to their insets'
for insets in 100 null '[100]'; do
    reject_safe_area "{\"9:16\": $insets}" '9:16 must be an object with top, right, bottom or left insets'
done
reject_safe_area '{"9:16": {upper: 100}}' '9:16 has unknown inset "upper"'
for inset in -1 '"100"' null; do
    reject_safe_area "{\"9:16\": {left: $inset}}" '9:16 inset "left" must be a number of frame units, 0 or more'
done
reject_safe_area '{"9:16": {top: 832}}' '9:16 leaves no room inside the 720 × 1280 frame'
reject_safe_area '{"9:16": {left: 400, right: 320}}' '9:16 leaves no room inside the 720 × 1280 frame'
jq '.films["safe-probe"].safeArea = {"9:16": {upper: 100}}' "$work/probe-manifest.json" > "$probe/film.json"
reject 'verify-film: film.json film "safe-probe" safeArea 9:16 has unknown inset "upper"' \
    ./verify-film "$probe/hold.json" preview "$work/probe.png"
cp "$work/probe-manifest.json" "$probe/film.json"

# Whether a "left top right bottom" box lies inside the box that follows it.
inside() {
    local left top right bottom
    read -r left top right bottom <<< "$1"
    (( left >= $2 && top >= $3 && right <= $4 && bottom <= $5 ))
}

# Kit components place type inside the safe area. The fixture's headlines are
# tall enough that centring them in the whole frame would run them under the
# controls at the bottom of a 9:16 frame. Everything brighter than the
# background must sit between 180 and 832 down and no nearer a side than 44.
fixture=films/kit-fixture
timeline="$fixture/safe-area.json"
for beat in 1 2; do
    still "headline-$beat" "$timeline" preview --beat "$beat" --still 1.5
    box=$(bright_box "$work/headline-$beat.png" 720 40)
    inside "$box" 44 180 676 832 || fail "Beat $beat draws type at $box, outside the safe area 44 180 676 832."
done
read -r _ top _ bottom <<< "$(bright_box "$work/headline-1.png" 720 40)"
(( bottom - top > 384 )) || fail "The fixture headline is $((bottom - top)) high, too short to prove the safe area moved it."

# The master draws the same frame one and a half times larger.
still headline-master "$timeline" master --beat 1 --still 1.5
box=$(bright_box "$work/headline-master.png" 1080 40)
inside "$box" 66 270 1014 1248 || fail "The master draws type at $box, outside the safe area 66 270 1014 1248."

# A film's own safe area moves the type, and no timeline changes.
film="$work/film"
cp -R "$fixture" "$film"
safe_area() {
    jq ".films[\"kit-fixture\"].safeArea = {\"9:16\": $1}" "$fixture/film.json" > "$film/film.json"
}
safe_area '{top: 500, right: 60, bottom: 60, left: 120}'
for beat in 1 2; do
    still "moved-$beat" "$film/safe-area.json" preview --beat "$beat" --still 1.5
    box=$(bright_box "$work/moved-$beat.png" 720 40)
    inside "$box" 120 500 660 1220 || fail "With its own safe area beat $beat draws type at $box, outside 120 500 660 1220."
done
cmp -s "$timeline" "$film/safe-area.json" || fail 'The safe-area override changed the timeline.'

# Type also keeps the brand kit's margin of two spacing units of 24, so a
# film that clears its insets still does not set type against the frame edge.
safe_area '{top: 0, right: 0, bottom: 0, left: 0}'
still open "$film/safe-area.json" preview --beat 1 --still 1.5
read -r left top right bottom <<< "$(bright_box "$work/open.png" 720 40)"
(( left >= 48 && left <= 50 )) || fail "Without insets the headline starts $left from the left edge. Expected the margin of 48."
(( top + bottom >= 1270 && top + bottom <= 1290 )) ||
    fail "Without insets the headline spans rows $top to $bottom and is not centred in the frame."
cp "$fixture/film.json" "$film/film.json"

# One pixel of a decoded still as rrggbb.
pixel() {
    ffmpeg -nostdin -v error -xerror -i "$1" -vf "crop=1:1:$2:$3,format=rgb24" -f rawvideo - | od -An -tx1 | tr -d ' \n'
}

# A region of a decoded still as raw pixels: width, height, left, top.
region() {
    ffmpeg -nostdin -v error -xerror -y -i "$1" -vf "crop=$3:$4:$5:$6,format=rgb24" -f rawvideo "$2"
}

# A still can be rendered with safe-area guides drawn over the picture. The
# guides are a magenta line round the safe area and a tint over what the
# controls cover. The picture inside the safe area is left as drawn.
still guided "$timeline" preview --beat 1 --still 1.5 --guides
[[ "$(ffprobe -v error -show_entries stream=codec_name,width,height -of csv=p=0 "$work/guided.png")" == png,720,1280 ]] ||
    fail 'The guided still is not a 720 × 1280 PNG.'
region "$work/headline-1.png" "$work/plain-inside.rgb" 632 652 44 180
region "$work/guided.png" "$work/guided-inside.rgb" 632 652 44 180
cmp -s "$work/plain-inside.rgb" "$work/guided-inside.rgb" || fail 'The guides changed the picture inside the safe area.'
for at in '360 179' '360 832' '43 500' '676 500'; do
    read -r x y <<< "$at"
    [[ "$(pixel "$work/guided.png" "$x" "$y")" == ff00ff ]] ||
        fail "The guide line is missing at $x, $y: found $(pixel "$work/guided.png" "$x" "$y")."
done
for at in '360 90' '360 1050' '20 500' '700 500'; do
    read -r x y <<< "$at"
    [[ "$(pixel "$work/headline-1.png" "$x" "$y")" == 10151c ]] || fail "The plain still is not background at $x, $y."
    read -r red green blue <<< "$(pixel "$work/guided.png" "$x" "$y" | sed 's/../0x& /g')"
    (( red > green + 40 && blue > green + 40 )) ||
        fail "The covered part of the frame is not tinted at $x, $y: found $(pixel "$work/guided.png" "$x" "$y")."
done

# The guides follow the profile and a film's own safe area, and they are
# drawn over any film, also one with a scene module of its own.
still guided-master "$timeline" master --beat 1 --still 1.5 --guides
region "$work/headline-master.png" "$work/plain-inside.rgb" 948 978 66 270
region "$work/guided-master.png" "$work/guided-inside.rgb" 948 978 66 270
cmp -s "$work/plain-inside.rgb" "$work/guided-inside.rgb" || fail 'At master the guides changed the picture inside the safe area.'
for at in '540 268' '540 1249' '64 700' '1015 700'; do
    read -r x y <<< "$at"
    [[ "$(pixel "$work/guided-master.png" "$x" "$y")" == ff00ff ]] ||
        fail "At master the guide line is missing at $x, $y: found $(pixel "$work/guided-master.png" "$x" "$y")."
done
jq '.films["safe-probe"].safeArea = {"9:16": {top: 100, bottom: 320}}' "$work/probe-manifest.json" > "$probe/film.json"
still probe-guided "$probe/hold.json" preview --still 0 --guides
[[ "$(bright_box "$work/probe-guided.png" 720 250)" == '44 100 676 960' ]] ||
    fail "The guides changed a film's own scene inside its safe area: $(bright_box "$work/probe-guided.png" 720 250)."
for at in '360 99' '360 960' '43 500' '676 500'; do
    read -r x y <<< "$at"
    [[ "$(pixel "$work/probe-guided.png" "$x" "$y")" == ff00ff ]] ||
        fail "The guide line of an overridden safe area is missing at $x, $y: found $(pixel "$work/probe-guided.png" "$x" "$y")."
done
[[ "$(pixel "$work/probe-guided.png" 360 140)" == ffffff ]] || fail 'The guides are still drawn at the format’s own top inset.'
cp "$work/probe-manifest.json" "$probe/film.json"

# Two guided stills of the same frame are the same picture.
still guided-again "$timeline" preview --beat 1 --still 1.5 --guides
region "$work/guided.png" "$work/guided.rgb" 720 1280 0 0
region "$work/guided-again.png" "$work/guided-again.rgb" 720 1280 0 0
cmp -s "$work/guided.rgb" "$work/guided-again.rgb" || fail 'Two guided stills of one frame differ.'

# Guides are for stills. An MP4 with guides is refused and nothing is published.
guided_cut="$work/guided.mp4"
reject 'render-film: Safe-area guides are drawn on stills only. Use --guides with --still' \
    ./render-film "$timeline" preview "$guided_cut" --guides
reject 'render-film: Safe-area guides are drawn on stills only. Use --guides with --still' \
    ./render-film "$timeline" preview "$guided_cut" --beat 1 --guides
[[ ! -e "$guided_cut" ]] || fail 'A cut with guides was published.'
[[ -z "$(find "$work" -name '.video-gen-*')" ]] || fail 'A refused cut left a staging folder.'

# Without the option a cut carries no guides.
cut="$work/clear.mp4"
[[ "$(./render-film "$timeline" preview "$cut" --beat 1)" == "$cut" ]] || fail 'The safe-area fixture did not render a beat.'
[[ "$(./verify-film "$timeline" preview "$cut" --beat 1 2>/dev/null)" == "$cut" ]] || fail 'The safe-area fixture beat did not verify.'
ffmpeg -nostdin -v error -xerror -i "$cut" -vf "select='eq(n,45)'" -frames:v 1 "$work/cut-frame.png"
read -r red green blue <<< "$(pixel "$work/cut-frame.png" 360 90 | sed 's/../0x& /g')"
(( red < 40 && green < 40 && blue < 50 )) || fail 'A cut rendered without the option carries the guide tint.'
