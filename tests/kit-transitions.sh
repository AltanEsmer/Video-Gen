#!/bin/bash
set -euo pipefail

cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

fail() {
    echo "$1" >&2
    exit 1
}

# Four beats of a second and a half. The first opens on a cut, and the
# others come in with a crossfade, a push and a wipe of half a second.
fixture=films/kit-fixture
timeline="$fixture/transitions.json"
[[ "$(jq -c '[.beats[].transition.name]' "$timeline")" == '[null,"crossfade","push","wipe"]' ]] ||
    fail 'The fixture does not bring its beats in with a cut, a crossfade, a push and a wipe.'

# The pixel checks use a copy of the fixture whose brand kit settles a
# headline within three frames, so that a frame in the middle of a
# transition holds two settled pictures. The same copy holds a timeline
# with the transitions taken out, which shows each beat on its own.
film="$work/film"
cp -R "$fixture" "$film"
jq '.motion.duration = 0.1' "$fixture/brand.json" > "$film/brand.json"
jq 'del(.beats[].transition)' "$timeline" > "$film/cuts.json"

# A decoded still as raw RGB. Arguments after the name go to render-film.
still() {
    local name=$1
    shift
    [[ "$(./render-film "$@" "$work/$name.png")" == "$work/$name.png" ]] || fail "No still for: $*"
    ffmpeg -nostdin -v error -xerror -i "$work/$name.png" -pix_fmt rgb24 -f rawvideo "$work/$name.rgb"
}

# Seconds at which a frame of a beat starts.
frame() {
    node -p "$1 / 30"
}

same() {
    cmp -s "$work/$1.rgb" "$work/$2.rgb"
}

# Checks on 720 × 1280 stills, read as raw RGB. Levels may differ by two.
#   differ A B                     the pictures differ in at least 5,000 pixels
#   blend X A B SHARE              each pixel of X is SHARE of the way from A to B
#   part X SOURCE X0 Y0 X1 Y1 DX DY   each pixel of X in the box matches the
#                                  pixel of SOURCE that lies DX, DY from it
measure() {
    (cd "$work" && node --input-type=module - "$@" <<'JS'
import { readFileSync } from 'node:fs';

const [check, ...names] = process.argv.slice(2);
const width = 720, height = 1280;
const read = name => {
  const pixels = readFileSync(`${name}.rgb`);
  if (pixels.length !== width * height * 3) throw new Error(`${name} is not a ${width} × ${height} still`);
  return pixels;
};
const stop = message => {
  console.error(message);
  process.exit(1);
};

if (check === 'differ') {
  const [a, b] = names.map(read);
  let count = 0;
  for (let at = 0; at < a.length; at += 3) {
    if (Math.abs(a[at] - b[at]) > 24 || Math.abs(a[at + 1] - b[at + 1]) > 24 || Math.abs(a[at + 2] - b[at + 2]) > 24) count++;
  }
  if (count < 5000) stop(`${names[0]} and ${names[1]} differ in only ${count} pixels`);
} else if (check === 'blend') {
  const [x, a, b] = names.slice(0, 3).map(read);
  const share = Number(names[3]);
  for (let at = 0; at < x.length; at++) {
    const expected = a[at] + share * (b[at] - a[at]);
    if (Math.abs(x[at] - expected) > 2) {
      const pixel = Math.floor(at / 3);
      stop(`${names[0]} has level ${x[at]} at ${pixel % width}, ${Math.floor(pixel / width)}. Expected ${expected.toFixed(1)}`);
    }
  }
} else if (check === 'part') {
  const [x, source] = names.slice(0, 2).map(read);
  const [x0, y0, x1, y1, dx, dy] = names.slice(2).map(Number);
  for (let row = y0; row < y1; row++) {
    for (let column = x0; column < x1; column++) {
      for (let channel = 0; channel < 3; channel++) {
        const got = x[(row * width + column) * 3 + channel];
        const expected = source[((row + dy) * width + column + dx) * 3 + channel];
        if (Math.abs(got - expected) > 2) {
          stop(`${names[0]} has level ${got} at ${column}, ${row}. Expected ${expected} from ${names[1]}`);
        }
      }
    }
  }
} else {
  stop(`Unknown check ${check}`);
}
JS
    )
}

# Each beat on its own: the last frame of one beat and a settled frame of the next.
still open "$film/cuts.json" preview --beat 1 --still "$(frame 44)"
still crossfade "$film/cuts.json" preview --beat 2 --still "$(frame 7)"
measure differ open crossfade || fail 'The first two beats of the fixture look the same.'

# A crossfade of 15 frames runs inside the incoming beat's first frames.
# Its eighth frame is halfway, and each pixel is halfway between the beats.
cp "$timeline" "$film/transitions.json"
still crossfade-before "$film/transitions.json" preview --beat 1 --still "$(frame 44)"
same crossfade-before open || fail 'The frame before a crossfade does not show the outgoing beat alone.'
still crossfade-middle "$film/transitions.json" preview --beat 2 --still "$(frame 7)"
measure blend crossfade-middle open crossfade 0.5 || fail 'The middle of a crossfade is not halfway between the two beats.'
measure differ crossfade-middle open || fail 'The middle of a crossfade does not show the incoming beat.'
measure differ crossfade-middle crossfade || fail 'The middle of a crossfade does not show the outgoing beat.'
still crossfade-after "$film/transitions.json" preview --beat 2 --still "$(frame 15)"
same crossfade-after crossfade || fail 'The first frame after a crossfade does not show the incoming beat alone.'

# A push from the right slides both beats to the left. Halfway, the left
# half of the frame shows the right half of the outgoing beat and the right
# half shows the left half of the incoming beat.
still push "$film/cuts.json" preview --beat 3 --still "$(frame 7)"
measure differ crossfade push || fail 'The second and third beats of the fixture look the same.'
still push-middle "$film/transitions.json" preview --beat 3 --still "$(frame 7)"
measure part push-middle crossfade 0 0 360 1280 360 0 || fail 'Halfway through a push the outgoing beat is not halfway out.'
measure part push-middle push 360 0 720 1280 -360 0 || fail 'Halfway through a push the incoming beat is not halfway in.'
still push-after "$film/transitions.json" preview --beat 3 --still "$(frame 15)"
same push-after push || fail 'The first frame after a push does not show the incoming beat alone.'

# A wipe from the left uncovers the incoming beat behind an edge that
# crosses the frame. Halfway, the left half shows the incoming beat and the
# right half the outgoing beat, both in place.
still wipe "$film/cuts.json" preview --beat 4 --still "$(frame 7)"
measure differ push wipe || fail 'The third and fourth beats of the fixture look the same.'
still wipe-middle "$film/transitions.json" preview --beat 4 --still "$(frame 7)"
measure part wipe-middle wipe 0 0 360 1280 0 0 || fail 'Halfway through a wipe the incoming beat is not uncovered on the left.'
measure part wipe-middle push 360 0 720 1280 0 0 || fail 'Halfway through a wipe the outgoing beat is not left on the right.'
still wipe-after "$film/transitions.json" preview --beat 4 --still "$(frame 15)"
same wipe-after wipe || fail 'The first frame after a wipe does not show the incoming beat alone.'

# Each can come in from another edge of the frame.
jq '.beats[2].transition.from = "top" | .beats[3].transition.from = "bottom"' "$timeline" > "$film/edges.json"
still push-top "$film/edges.json" preview --beat 3 --still "$(frame 7)"
measure part push-top push 0 0 720 640 0 640 || fail 'Halfway through a push from the top the incoming beat is not halfway in.'
measure part push-top crossfade 0 640 720 1280 0 -640 || fail 'Halfway through a push from the top the outgoing beat is not halfway out.'
still wipe-bottom "$film/edges.json" preview --beat 4 --still "$(frame 7)"
measure part wipe-bottom wipe 0 640 720 1280 0 0 || fail 'Halfway through a wipe from the bottom the incoming beat is not uncovered below.'
measure part wipe-bottom push 0 0 720 640 0 0 || fail 'Halfway through a wipe from the bottom the outgoing beat is not left above.'
