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

# Checks on stills read as raw RGB, 720 × 1280 unless SIZE gives another
# size. Levels may differ by two.
#   differ A B                     the pictures differ in at least 5,000 pixels
#   close A B                      the pictures differ by two levels or less on average
#   blend X A B SHARE              each pixel of X is SHARE of the way from A to B
#   part X SOURCE X0 Y0 X1 Y1 DX DY   each pixel of X in the box matches the
#                                  pixel of SOURCE that lies DX, DY from it
measure() {
    (cd "$work" && node --input-type=module - "$@" <<'JS'
import { readFileSync } from 'node:fs';

const [check, ...names] = process.argv.slice(2);
const [width, height] = (process.env.SIZE ?? '720x1280').split('x').map(Number);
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
} else if (check === 'close') {
  const [a, b] = names.map(read);
  let total = 0;
  for (let at = 0; at < a.length; at++) total += Math.abs(a[at] - b[at]);
  if (total / a.length > 2) stop(`${names[0]} and ${names[1]} differ by ${(total / a.length).toFixed(2)} levels on average`);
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

# A transition takes its time from the incoming beat, so the film is the
# same length with and without it.
cut="$work/transitions.mp4"
[[ "$(./render-film "$timeline" preview "$cut")" == "$cut" ]] || fail 'The fixture did not render a preview.'
plain="$work/cuts.mp4"
[[ "$(./render-film "$film/cuts.json" preview "$plain")" == "$plain" ]] || fail 'The fixture did not render without transitions.'
for film_cut in "$cut" "$plain"; do
    [[ "$(ffprobe -v error -select_streams v:0 -show_entries stream=duration,nb_frames -of csv=p=0 "$film_cut")" == 6.000000,180 ]] ||
        fail "$film_cut is not 180 frames long."
done
[[ "$(./verify-film "$timeline" preview "$cut" 2>/dev/null)" == "$cut" ]] || fail 'The preview did not verify.'

# Invalid transitions are rejected before drawing with the beat's label.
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

# Nothing comes before the first beat, and a transition fits inside its beat.
reject_edit '.beats[0].transition = {name: "crossfade", duration: 0.5}' \
    'Beat 1 (Open) is the first beat, so no transition can bring it in'
reject_edit '.beats[1].transition.duration = 1.6' \
    'Beat 2 (Crossfade) transition crossfade lasts 1.6 seconds, longer than its beat of 1.5 seconds'
reject_edit '.beats[2].duration = 0.4' \
    'Beat 3 (Push) transition push lasts 0.5 seconds, longer than its beat of 0.4 seconds'
reject_edit '.beats[1].transition = "crossfade"' 'Beat 2 (Crossfade) transition must be an object with a name'
reject_edit '.beats[1].transition.name = "dissolve"' 'Beat 2 (Crossfade) has unknown transition "dissolve"'
reject_edit '.beats[1].transition.name = "../transitions"' 'Beat 2 (Crossfade) has unknown transition "../transitions"'
reject_edit 'del(.beats[1].transition.duration)' 'Beat 2 (Crossfade) transition crossfade requires a duration'
for duration in 0 -0.5 '"short"'; do
    reject_edit ".beats[3].transition.duration = $duration" 'Beat 4 (Wipe) transition wipe duration must be positive'
done
reject_edit '.beats[3].transition.duration = 0.01' 'Beat 4 (Wipe) transition wipe duration must be at least one frame'
reject_edit '.beats[1].transition.motion = {name: "bounce"}' 'Beat 2 (Crossfade) transition crossfade has unknown motion "bounce"'
reject_edit '.beats[2].transition.motion = {name: "overshoot", amount: 4}' \
    'Beat 3 (Push) transition push motion overshoot parameter "amount" must be between 0 and 3'
reject_edit '.beats[2].transition.motion = "linear"' 'Beat 3 (Push) transition push motion must be an object with a name'
reject_edit '.beats[2].transition.from = "middle"' \
    'Beat 3 (Push) transition push setting "from" must be one of left, right, top, bottom'
reject_edit '.beats[1].transition.from = "left"' 'Beat 2 (Crossfade) transition crossfade has unknown setting "from"'
reject_edit '.beats[3].transition.softness = 0.2' 'Beat 4 (Wipe) transition wipe has unknown setting "softness"'
reject_edit '.beats[1].transition = {name: "cut", duration: 0.5}' 'Beat 2 (Crossfade) transition cut has unknown setting "duration"'
jq '.beats[1].transition.name = "dissolve"' "$timeline" > "$film/edit.json"
reject 'verify-film: Beat 2 (Crossfade) has unknown transition "dissolve"' ./verify-film "$film/edit.json" preview "$cut"

# Only the kit's standard scene draws a transition. A film with its own scene
# module would silently show a cut, so the command refuses it before drawing.
cp -R films/motion-study "$work/study"
jq '.beats[1].transition = {name: "push", duration: 0.5}' films/motion-study/original.json > "$work/study/pushed.json"
reject "render-film: Beat 2 (Settle) transition push needs the kit's standard scene, which is the only scene that draws transitions" \
    ./render-film "$work/study/pushed.json" preview "$rejected" --still 0
[[ ! -e "$rejected" ]] || fail "A rejected render published $rejected."

# A cut is the default and may be named, on the first beat too. A
# transition may last as long as its beat.
jq '.beats[0].transition = {name: "cut"} | .beats[1].transition = {name: "cut"} | .beats[2].transition.duration = 1.5' \
    "$timeline" > "$film/named-cut.json"
still named-cut "$film/named-cut.json" preview --beat 2 --still "$(frame 7)"
same named-cut crossfade || fail 'A beat that names a cut does not come in on a cut.'

# A transition follows its motion. Ease-in-cubic has covered an eighth of
# the way when half the time has passed.
jq '.beats[1].transition.motion = {name: "ease-in-cubic"}' "$timeline" > "$film/eased.json"
still eased "$film/eased.json" preview --beat 2 --still "$(frame 7)"
measure blend eased open crossfade 0.125 || fail 'Halfway through an ease-in-cubic crossfade the picture is not an eighth of the way.'

# Changing a transition's duration is a timing-only revision: a new
# timeline that differs in that one number. The crossfade now takes 9
# frames, so its fifth frame is halfway, its eighth is eight tenths of the
# way and the tenth frame of the beat shows the incoming beat alone.
jq '.beats[1].transition.duration = 0.3' "$timeline" > "$film/revision.json"
diff <(jq -S 'del(.beats[1].transition.duration)' "$timeline") <(jq -S 'del(.beats[1].transition.duration)' "$film/revision.json") ||
    fail 'The revision changes more than the duration of one transition.'
still revision-middle "$film/revision.json" preview --beat 2 --still "$(frame 4)"
measure blend revision-middle open crossfade 0.5 || fail 'The fifth frame of a nine-frame crossfade is not halfway.'
still revision-late "$film/revision.json" preview --beat 2 --still "$(frame 7)"
measure blend revision-late open crossfade 0.8 || fail 'The eighth frame of a nine-frame crossfade is not eight tenths of the way.'
still revision-after "$film/revision.json" preview --beat 2 --still "$(frame 9)"
same revision-after crossfade || fail 'The first frame after the shorter crossfade does not show the incoming beat alone.'
still original-tenth "$film/transitions.json" preview --beat 2 --still "$(frame 9)"
same original-tenth crossfade && fail 'The tenth frame of the original crossfade already shows the incoming beat alone.'
revised="$work/revision.mp4"
[[ "$(./render-film "$film/revision.json" preview "$revised")" == "$revised" ]] || fail 'The revision did not render.'
[[ "$(ffprobe -v error -select_streams v:0 -show_entries stream=duration,nb_frames -of csv=p=0 "$revised")" == 6.000000,180 ]] ||
    fail 'The revision changed the length of the film.'

# A still names a time in the whole film or in one beat, and shows the
# transition as the film does at that time.
still whole-film "$film/transitions.json" preview --still "$(frame 52)"
same whole-film crossfade-middle || fail 'A still of the whole film at a transition differs from the still of its beat.'

# A beat exported alone starts with its transition, as in the whole film,
# and keeps its length.
decoded() {
    ffmpeg -nostdin -v error -xerror -y -i "$1" -vf "select=eq(n\,$2)" -frames:v 1 -pix_fmt rgb24 -f rawvideo "$work/$3.rgb"
}
beat="$work/beat.mp4"
[[ "$(./render-film "$film/transitions.json" preview "$beat" --beat 2)" == "$beat" ]] || fail 'A beat with a transition did not export.'
[[ "$(ffprobe -v error -select_streams v:0 -show_entries stream=nb_frames -of csv=p=0 "$beat")" == 45 ]] ||
    fail 'The exported beat is not 45 frames long.'
[[ "$(./verify-film "$film/transitions.json" preview "$beat" --beat 2 2>/dev/null)" == "$beat" ]] || fail 'The exported beat did not verify.'
decoded "$beat" 7 beat-middle
measure close beat-middle crossfade-middle || fail 'The exported beat does not show the middle of its transition.'
decoded "$beat" 15 beat-after
measure close beat-after crossfade || fail 'The exported beat does not show itself alone after its transition.'
whole="$work/whole.mp4"
[[ "$(./render-film "$film/transitions.json" preview "$whole")" == "$whole" ]] || fail 'The film did not render.'
decoded "$whole" 52 whole-middle
measure close whole-middle crossfade-middle || fail 'The film does not show the middle of the crossfade on frame 52.'
decoded "$whole" 60 whole-after
measure close whole-after crossfade || fail 'The film does not show the second beat alone on frame 60.'

# The master cuts on the same frames as the preview. Every shutter sample
# of an output frame stays within its beat and on one side of the end of a
# transition: the frame before the crossfade shows the outgoing beat alone,
# its eighth frame is halfway and the frame after it shows the incoming
# beat alone.
master() {
    SIZE=1080x1920 "$@"
}
still master-open "$film/cuts.json" master --beat 1 --still "$(frame 44)"
still master-crossfade "$film/cuts.json" master --beat 2 --still "$(frame 15)"
still master-before "$film/transitions.json" master --beat 1 --still "$(frame 44)"
same master-before master-open || fail 'At master the frame before a crossfade does not show the outgoing beat alone.'
still master-middle "$film/transitions.json" master --beat 2 --still "$(frame 7)"
master measure blend master-middle master-open master-crossfade 0.5 || fail 'At master the middle of a crossfade is not halfway between the two beats.'
still master-last "$film/transitions.json" master --beat 2 --still "$(frame 14)"
same master-last master-crossfade && fail 'At master the last frame of a crossfade shows the incoming beat alone.'
still master-after "$film/transitions.json" master --beat 2 --still "$(frame 15)"
same master-after master-crossfade || fail 'At master the first frame after a crossfade does not show the incoming beat alone.'
still preview-last "$film/transitions.json" preview --beat 2 --still "$(frame 14)"
same preview-last crossfade && fail 'At preview the last frame of a crossfade shows the incoming beat alone.'

# One beat with a transition renders and verifies at master.
master_beat="$work/master.mp4"
[[ "$(./render-film "$timeline" master "$master_beat" --beat 3)" == "$master_beat" ]] || fail 'The fixture did not render a master beat.'
[[ "$(ffprobe -v error -select_streams v:0 -show_entries stream=width,height,nb_frames -of csv=p=0 "$master_beat")" == 1080,1920,45 ]] ||
    fail 'The master beat is not 45 frames of 1080 × 1920.'
[[ "$(./verify-film "$timeline" master "$master_beat" --beat 3 2>/dev/null)" == "$master_beat" ]] || fail 'The master beat did not verify.'
