#!/bin/bash
set -euo pipefail

cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

fail() {
    echo "$1" >&2
    exit 1
}

# A copy of the kit fixture, so its brand kit can be edited beside an
# untouched timeline.
film="$work/film"
cp -R films/kit-fixture "$film"
timeline="$film/headline.json"
brand="$film/brand.json"
cp "$brand" "$work/base-brand.json"
cp "$film/credits.json" "$work/base-credits.json"
saved=$(shasum "$timeline")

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

# The colour of an eight-pixel square of a decoded still, as rrggbb.
colour_at() {
    ffmpeg -nostdin -v error -xerror -i "$1" -vf "crop=8:8:$2:$3,scale=1:1,format=rgb24" -f rawvideo - | od -An -tx1 | tr -d ' \n'
}

near() {
    node -e '
        const [a, b] = process.argv.slice(1).map(hex => hex.match(/../g).map(pair => parseInt(pair, 16)));
        process.exit(a.every((level, channel) => Math.abs(level - b[channel]) <= 3) ? 0 : 1);
    ' "$1" "$2"
}

stills=0
still() {
    stills=$((stills + 1))
    picture="$work/still-$stills.png"
    [[ "$(./render-film "$@" "$picture")" == "$picture" ]] || fail "No still for: $*"
}

# Editing a brand kit colour changes the measured colour of the next still.
still "$timeline" preview --beat 1 --still 1.5
near "$(colour_at "$picture" 0 0)" 10151c || fail 'The fixture background is not the brand kit background.'
(( $(count_colour "$picture" ff7a4d) > 200 )) || fail 'The fixture accent is not drawn.'

jq '.colours.background = "#203a2c" | .colours.accents.ember = "#3d7bff"' "$work/base-brand.json" > "$brand"
still "$timeline" preview --beat 1 --still 1.5
near "$(colour_at "$picture" 0 0)" 203a2c ||
    fail "A brand kit background edit left the background at $(colour_at "$picture" 0 0)."
(( $(count_colour "$picture" 3d7bff) > 200 )) || fail 'A brand kit accent edit did not change the accent.'
(( $(count_colour "$picture" ff7a4d) == 0 )) || fail 'The old accent is still drawn after a brand kit edit.'
[[ "$(shasum "$timeline")" == "$saved" ]] || fail 'The timeline changed during a brand kit edit.'
cp "$work/base-brand.json" "$brand"

# A timeline chooses an accent by name. Without a choice it takes the first.
jq '.accent = "mint"' "$timeline" > "$film/mint.json"
still "$film/mint.json" preview --beat 1 --still 1.5
(( $(count_colour "$picture" 4fd1a5) > 200 )) || fail 'The accent a timeline names is not drawn.'
(( $(count_colour "$picture" ff7a4d) == 0 )) || fail 'An accent the timeline does not name is drawn.'
jq 'del(.accent)' "$timeline" > "$film/unnamed.json"
still "$film/unnamed.json" preview --beat 1 --still 1.5
(( $(count_colour "$picture" ff7a4d) > 200 )) || fail 'A timeline without an accent does not take the first accent.'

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

output="$work/rejected.png"
reject_render() {
    reject "render-film: $1" ./render-film "$2" preview "$output" --still 0
    [[ ! -e "$output" ]] || fail "A rejected render published $output."
}

# A timeline carries no colour values, so an accent is one of the brand kit's names.
jq '.accent = "#ff7a4d"' "$timeline" > "$film/edit.json"
reject_render "Timeline accent must name one of the brand kit's accents: ember, mint" "$film/edit.json"
jq '.accent = "rust"' "$timeline" > "$film/edit.json"
reject_render "Timeline accent must name one of the brand kit's accents: ember, mint" "$film/edit.json"

reject_brand() {
    jq "$1" "$work/base-brand.json" > "$brand"
    reject_render "$2" "$timeline"
}

# Text must reach 4.5 to 1 against both background roles. On white, #767676
# has a contrast of 4.54 to 1 and #777777 has 4.48 to 1.
readable='.colours.background = "#ffffff" | .colours.surface = "#ffffff" | .colours.text = "#767676" | .colours.mutedText = "#767676"'
jq "$readable" "$work/base-brand.json" > "$brand"
still "$timeline" preview --beat 1 --still 1.5
(( $(count_colour "$picture" 767676) > 2000 )) || fail 'A palette at 4.54 to 1 did not draw its text.'
reject_brand "$readable | .colours.mutedText = \"#777777\"" \
    'brand.json colour "mutedText" has a contrast of 4.48 to 1 against "background". Text needs at least 4.5 to 1'
reject_brand "$readable | .colours.text = \"#777777\"" \
    'brand.json colour "text" has a contrast of 4.48 to 1 against "background"'
reject_brand '.colours.surface = "#e8e4da"' 'brand.json colour "text" has a contrast of 1.13 to 1 against "surface"'
jq '.colours.mutedText = "#777777" | .colours.background = "#ffffff"' "$work/base-brand.json" > "$brand"
reject 'verify-film: brand.json colour "text" has a contrast of' ./verify-film "$timeline" preview "$picture"

# Colour roles are fixed and written as #rrggbb.
reject_brand 'del(.colours.surface)' 'brand.json colour "surface" must be a colour written as #rrggbb'
reject_brand '.colours.text = "white"' 'brand.json colour "text" must be a colour written as #rrggbb'
reject_brand '.colours.accents.ember = "#fff"' 'brand.json accent "ember" must be a colour written as #rrggbb'
reject_brand '.colours.accents = {}' 'brand.json colours accents must name at least one accent'
reject_brand '.colours.highlight = "#ffffff"' 'brand.json colours has unknown setting "highlight"'
reject_brand '.colors = .colours' 'brand.json has unknown setting "colors"'

# Fonts and the logo are files in the film folder, credited like every asset.
reject_brand '.fonts[0].files[1] = "fonts/missing.woff2"' \
    'brand.json font 1 file "fonts/missing.woff2" is not a file inside the film folder'
reject_brand '.fonts[0].files = []' 'brand.json font 1 files must list at least one font file'
reject_brand '.fonts = []' 'brand.json fonts must list at least one font'
reject_brand '.fonts[0].weight = 950' 'brand.json font 1 weight must be a whole number between 100 and 900'
reject_brand '.fonts += [.fonts[0]]' 'brand.json font 2 repeats weight 700'
reject_brand '.logo = "logo/missing.svg"' 'brand.json logo "logo/missing.svg" is not a file inside the film folder'
reject_brand 'del(.logo)' 'brand.json logo null is not a file inside the film folder'
printf '<svg xmlns="http://www.w3.org/2000/svg" width="8" height="8"/>' > "$work/outside.svg"
reject_brand '.logo = "../outside.svg"' 'brand.json logo "../outside.svg" is not a file inside the film folder'
cp "$work/base-brand.json" "$brand"
jq 'del(.assets[2])' "$work/base-credits.json" > "$film/credits.json"
reject_render 'Asset brand.logo is missing from credits.json' "$timeline"
jq 'del(.assets[0])' "$work/base-credits.json" > "$film/credits.json"
reject_render 'Asset brand.font.700.0 is missing from credits.json' "$timeline"
cp "$work/base-credits.json" "$film/credits.json"

# Spacing, corner radius and motion style are checked against their ranges.
reject_brand '.spacing = 0' 'brand.json spacing must be between 1 and 200'
reject_brand 'del(.cornerRadius)' 'brand.json cornerRadius must be between 0 and 200'
reject_brand '.motion.entry = {name: "bounce"}' 'brand.json entry has unknown motion "bounce"'
reject_brand '.motion.entry = {name: "overshoot", amount: 4}' \
    'brand.json entry motion overshoot parameter "amount" must be between 0 and 3'
reject_brand 'del(.motion.entry)' 'brand.json entry motion must be an object with a name'
reject_brand '.motion.duration = 0' 'brand.json motion duration must be between 0.1 and 5'
reject_brand '.motion.stagger = 0.5' 'brand.json motion stagger must be between 0 and 0.45'
reject_brand '.motion.pace = "calm"' 'brand.json motion has unknown setting "pace"'

printf '{' > "$brand"
reject_render 'Cannot read brand.json' "$timeline"
rm "$brand"
reject_render "The kit's standard scene needs a brand kit. Missing brand.json next to the timeline" "$timeline"
cp "$work/base-brand.json" "$brand"

# Type comes from the brand kit's font files alone. A file that is not a font
# stops the render, and no other font stands in for it.
cp "$film/fonts/noto-sans-latin.woff2" "$work/latin.woff2"
printf 'not a font' > "$film/fonts/noto-sans-latin.woff2"
reject_render 'Brand kit font fonts/noto-sans-latin.woff2 cannot be loaded' "$timeline"
cp "$work/latin.woff2" "$film/fonts/noto-sans-latin.woff2"
cp "$film/logo/mark.svg" "$work/mark.svg"
printf 'not a logo' > "$film/logo/mark.svg"
reject_render 'Brand kit logo logo/mark.svg cannot be decoded' "$timeline"
cp "$work/mark.svg" "$film/logo/mark.svg"
if grep -rnEiw 'serif|sans-serif|monospace|system-ui|cursive|fantasy|arial|helvetica' harness/view/kit; then
    fail 'The kit names a font outside the brand kit.'
fi

# A film with its own scene module receives the brand kit and the frame size
# in its settings, and draws a kit component beside its own object: a mint
# block across the left half of the top of the frame, on the surface colour.
cat > "$film/own-scene.mjs" <<'JS'
import * as THREE from 'three';
import { createKit } from '/harness/view/kit/kit.mjs';

export async function createFilm(settings) {
  const { brand, frame, width, height, beats } = settings;
  if (frame.width !== 720 || frame.height !== 1280) throw new Error(`Unexpected frame ${frame.width} × ${frame.height}`);
  const kit = await createKit(settings);
  const renderer = new THREE.WebGLRenderer({ antialias: true, preserveDrawingBuffer: true });
  renderer.setSize(width, height);
  const scene = new THREE.Scene();
  scene.background = new THREE.Color(brand.colours.surface);
  const block = new THREE.Mesh(
    new THREE.PlaneGeometry(frame.width / 2, 200),
    new THREE.MeshBasicMaterial({ color: brand.colours.accents.mint }),
  );
  kit.place(block, frame.width / 4, 100);
  const headline = await kit.component(beats[0], 0);
  scene.add(block, headline.object);
  const camera = kit.camera();
  return {
    canvas: renderer.domElement,
    draw(context) {
      headline.update(context);
      renderer.render(scene, camera);
    },
  };
}
JS
jq '.films.own = {scene: "own-scene.mjs"}' films/kit-fixture/film.json > "$film/film.json"
jq '.film = "own"' "$timeline" > "$film/own.json"
still "$film/own.json" preview --beat 1 --still 1.5
near "$(colour_at "$picture" 340 20)" 4fd1a5 || fail 'The film’s own object is not drawn from the brand kit and frame size.'
near "$(colour_at "$picture" 372 20)" 1b2430 || fail 'The film’s own scene is not on the brand kit surface.'
(( $(count_colour "$picture" f5f1e8) > 2000 )) || fail 'The film’s own scene did not draw the kit headline.'
still "$film/own.json" master --beat 1 --still 1.5
near "$(colour_at "$picture" 510 30)" 4fd1a5 || fail 'The master did not lay the film’s own object out in the same frame.'
near "$(colour_at "$picture" 558 30)" 1b2430 || fail 'The master did not lay the film’s own object out in the same frame.'
(( $(count_colour "$picture" f5f1e8) > 4500 )) || fail 'The master of the film’s own scene did not draw the kit headline.'
