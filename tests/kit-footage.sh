#!/bin/bash
set -euo pipefail

cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

fail() {
    echo "$1" >&2
    exit 1
}

fixture=films/kit-fixture
film="$work/film"
cp -R "$fixture" "$film"
mkdir "$film/footage"

# A recording in which every frame is one flat colour that names its frame:
# frame n has red, green and blue levels of 51 times the digits of n in base
# six, so frames 0 to 215 are distinct and neighbours differ in blue.
record() {
    local output=$1 rate=$2 frames=$3
    shift 3
    ffmpeg -nostdin -v error -f lavfi -i "color=c=black:s=320x180:r=$rate" \
        -vf "format=gbrp,geq=r='51*mod(floor(N/36),6)':g='51*mod(floor(N/6),6)':b='51*mod(N,6)',format=yuv420p" \
        -frames:v "$frames" "$@" "$output"
}

credit() {
    jq --arg path "$1" '.assets += [{path: $path, author: "Video-Gen", source: "Original fixture recording generated with FFmpeg", licence: "Original"}]' \
        "$2" > "$2.next"
    mv "$2.next" "$2"
}

record "$film/footage/demo.mp4" 30 150 -c:v libx264 -g 10
credit footage/demo.mp4 "$film/credits.json"

# A timeline of one device frame that plays the recording from 0.5 seconds in.
jq -n '{
    film: "kit-fixture", accent: "mint",
    assets: { demo: "footage/demo.mp4" },
    beats: [{ title: "Recording", duration: 3, component: { name: "device-frame", footage: "demo", start: 0.5 } }]
}' > "$film/footage.json"

# The footage frame shown on each of the given film frames of a decoded cut,
# read from the colour at the middle of the phone's screen.
shown() {
    local cut=$1 x=$2 y=$3 select
    shift 3
    select=$(printf 'eq(n,%s)+' "$@")
    ffmpeg -nostdin -v error -xerror -i "$cut" -vf "select='${select%+}',format=rgb24,crop=1:1:$x:$y" \
        -fps_mode passthrough -f rawvideo - | node -e '
            const chunks = [];
            process.stdin.on("data", chunk => chunks.push(chunk)).on("end", () => {
                const pixels = Buffer.concat(chunks);
                const codes = [];
                for (let at = 0; at < pixels.length; at += 3) {
                    const [red, green, blue] = [0, 1, 2].map(channel => pixels[at + channel] / 51);
                    const off = Math.max(...[red, green, blue].map(level => Math.abs(level - Math.round(level))));
                    codes.push(off > 0.2 ? "?" : Math.round(red) * 36 + Math.round(green) * 6 + Math.round(blue));
                }
                console.log(codes.join(" "));
            });
        '
}

frames="30 31 32 40 41 59 60 75 88 89"

# The preview shows footage frame 15 + n on the n-th frame of the beat.
cut="$work/preview.mp4"
[[ "$(./render-film "$film/footage.json" preview "$cut")" == "$cut" ]] || fail 'The footage fixture did not render a preview.'
expected=$(for f in $frames; do printf '%s ' $((15 + f)); done)
[[ "$(shown "$cut" 360 506 $frames)" == "${expected% }" ]] ||
    fail "The preview shows footage frames $(shown "$cut" 360 506 $frames), not ${expected% }."

# Nothing is left beside the output: the decoded frames lived in a staging
# area that the command removed.
[[ "$(ls -A "$work" | grep -c '^\.video-gen-' || true)" == 0 ]] || fail 'A staging area was left in the output folder.'

# Two renders decode to the same frames, also with outbound network denied.
frames_of() {
    ffmpeg -nostdin -v error -xerror -i "$1" -map 0:v:0 -f framemd5 "$1.md5"
}
frames_of "$cut"
repeat="$work/repeat.mp4"
[[ "$(./render-film "$film/footage.json" preview "$repeat")" == "$repeat" ]] || fail 'The footage fixture did not render twice.'
frames_of "$repeat"
cmp "$cut.md5" "$repeat.md5" || fail 'Two renders of the footage fixture decode to different frames.'
if command -v sandbox-exec >/dev/null; then
    offline="$work/offline.mp4"
    [[ "$(sandbox-exec -p '(version 1)(allow default)(deny network-outbound)' \
        ./render-film "$film/footage.json" preview "$offline")" == "$offline" ]] || fail 'The footage fixture did not render offline.'
    frames_of "$offline"
    cmp "$cut.md5" "$offline.md5" || fail 'An offline render of the footage fixture decodes to different frames.'
fi

# One beat of the master at the same offset. The master draws three shutter
# samples per frame, and a level that is not exactly one footage frame's
# would show that a sample drew another frame.
jq '.beats[0].duration = 1.5' "$film/footage.json" > "$film/master.json"
master="$work/master.mp4"
[[ "$(./render-film "$film/master.json" master "$master")" == "$master" ]] || fail 'The footage fixture did not render a master.'
frames="24 25 26 27 33 34 35 36 43 44"
expected=$(for f in $frames; do printf '%s ' $((15 + f)); done)
[[ "$(shown "$master" 540 759 $frames)" == "${expected% }" ]] ||
    fail "The master shows footage frames $(shown "$master" 540 759 $frames), not ${expected% }."
[[ "$(./verify-film "$film/master.json" master "$master" 2>/dev/null)" == "$master" ]] || fail 'The footage master did not verify.'

# Recordings of other frame rates, formats and codecs are conformed to 30 fps.
# Film frame n shows the footage frame at time n / 30, which is source frame
# n * rate / 30 within one frame, and the footage frames never run backwards.
conformed() {
    local name=$1 rate=$2 file=$3 last
    jq --arg file "$file" '.assets.demo = $file | .beats[0].component.start = 0 | .beats[0].duration = 2' "$film/footage.json" > "$film/$name.json"
    local cut="$work/$name.mp4"
    [[ "$(./render-film "$film/$name.json" preview "$cut")" == "$cut" ]] || fail "The $name recording did not render."
    local f got want previous=-1
    for f in 30 37 44 51 58; do
        got=$(shown "$cut" 360 506 $f)
        want=$(( (f * rate + 15) / 30 ))
        [[ $got != '?' ]] && (( got >= want - 1 && got <= want + 1 && got >= previous )) ||
            fail "The $name recording shows frame $got on film frame $f. Expected about $want."
        previous=$got
    done
}
record "$film/footage/rate25.mp4" 25 120 -c:v libx264
record "$film/footage/rate60.mov" 60 240 -c:v prores_ks
record "$film/footage/rate24.webm" 24 96 -c:v libvpx-vp9 -b:v 1M
for file in rate25.mp4 rate60.mov rate24.webm; do credit "footage/$file" "$film/credits.json"; done
conformed rate25 25 footage/rate25.mp4
conformed rate60 60 footage/rate60.mov
conformed rate24 24 footage/rate24.webm

# A transition into a second beat of footage draws the outgoing beat at its
# last frame. The cut, one beat and the whole film render, so every frame
# that drawing asks for was prepared. The incoming beat settles on its own
# frames: footage frame 60 + n on its n-th frame.
jq '.beats += [{title: "Second", duration: 2, transition: {name: "crossfade", duration: 0.3}, component: {name: "device-frame", footage: "demo", start: 2}}]
    | .beats[0].duration = 2' "$film/footage.json" > "$film/transition.json"
whole="$work/transition.mp4"
[[ "$(./render-film "$film/transition.json" preview "$whole")" == "$whole" ]] || fail 'The footage fixture with a transition did not render.'
[[ "$(shown "$whole" 360 506 90 100 119)" == "$((60 + 30)) $((60 + 40)) $((60 + 59))" ]] ||
    fail "The second beat shows footage frames $(shown "$whole" 360 506 90 100 119)."
second="$work/second.mp4"
[[ "$(./render-film "$film/transition.json" preview "$second" --beat 2)" == "$second" ]] || fail 'The second beat did not render by itself.'
[[ "$(shown "$second" 360 506 30 40 59)" == "$((60 + 30)) $((60 + 40)) $((60 + 59))" ]] ||
    fail "The second beat alone shows footage frames $(shown "$second" 360 506 30 40 59)."
[[ "$(./render-film "$film/transition.json" preview "$work/transition.png" --beat 2 --still 0)" == "$work/transition.png" ]] ||
    fail 'The first frame of the transition did not render as a still.'

# Sound in a recording is ignored: a recording with a loud tone adds nothing
# to the cut, which stays as silent as a cut without sound cues.
ffmpeg -nostdin -v error -f lavfi -i "sine=frequency=440:duration=5" -i "$film/footage/demo.mp4" -map 1:v -map 0:a -c:v copy -c:a aac -shortest "$film/footage/loud.mp4"
credit footage/loud.mp4 "$film/credits.json"
jq '.assets.demo = "footage/loud.mp4"' "$film/footage.json" > "$film/loud.json"
loud="$work/loud.mp4"
[[ "$(./render-film "$film/loud.json" preview "$loud")" == "$loud" ]] || fail 'The recording with sound did not render.'
[[ "$(ffmpeg -nostdin -v error -i "$loud" -map 0:a:0 -f s16le - | od -v -An -tu1 | tr -s ' \n' '\n' | sort -u | grep -v '^$' | tr '\n' ' ')" == '0 ' ]] ||
    fail 'The sound of a recording reached the cut.'

# Footage that cannot be drawn is rejected before drawing, naming the beat.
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

rejected="$work/rejected.mp4"
reject_edit() {
    jq "$1" "$film/transition.json" > "$film/rejected.json"
    reject "render-film: $2" ./render-film "$film/rejected.json" "${3:-preview}" "$rejected"
    [[ ! -e "$rejected" ]] || fail "A rejected render published $rejected."
    [[ "$(ls -A "$work" | grep -c '^\.video-gen-' || true)" == 0 ]] || fail 'A rejected render left a staging area.'
}

# The recording has 150 frames. Beat 2 starting at 4.5 seconds needs 135 + 60 of them.
reject_edit '.beats[1].component.start = 4.5' \
    'Beat 2 (Second) footage "demo" is too short: the beat needs footage frames 135 to 194 at 30 fps and the recording has 150'
reject_edit '.beats[0].component.start = 4.5' \
    'Beat 1 (Recording) footage "demo" is too short'
reject_edit '.beats[1].component.start = 4.5' 'Beat 2 (Second) footage "demo" is too short' master
# A 60 fps recording of 239 frames decodes to 120 frames at 30 fps, so a beat
# of four seconds that uses the last of them is long enough. A beat of 4.1
# seconds needs one more and is refused.
record "$film/footage/fast.mp4" 60 239 -c:v libx264 -g 10
credit footage/fast.mp4 "$film/credits.json"
jq -n '{ film: "kit-fixture", accent: "mint", assets: { fast: "footage/fast.mp4" },
    beats: [{ title: "Fast", duration: 4, component: { name: "device-frame", footage: "fast" } }] }' > "$film/fast.json"
[[ "$(./render-film "$film/fast.json" preview "$work/fast.png" --still 3.9)" == "$work/fast.png" ]] ||
    fail 'A beat that uses the last frame of a 60 fps recording of 239 frames was refused.'
jq '.beats[0].duration = 4.1' "$film/fast.json" > "$film/rejected.json"
reject 'render-film: Beat 1 (Fast) footage "fast" is too short: the beat needs footage frames 0 to 122 at 30 fps and the recording has 120' \
    ./render-film "$film/rejected.json" preview "$work/fast2.png" --still 0

# Stopping a render with SIGINT or SIGTERM removes its staging area and the
# decoded footage frames in it, and leaves nothing beside the output path.
for signal in INT TERM; do
    mkdir "$work/stopped-$signal"
    ./render-film "$film/footage.json" preview "$work/stopped-$signal/cut.mp4" > /dev/null 2>&1 &
    pid=$!
    for _ in $(seq 1 200); do
        [[ -n "$(ls -A "$work/stopped-$signal")" ]] && break
        sleep 0.05
    done
    [[ -n "$(ls -A "$work/stopped-$signal")" ]] || fail "The render never made a staging area for $signal."
    sleep 0.5
    kill -s "$signal" "$pid"
    if wait "$pid"; then fail "A render stopped with $signal reported success."; fi
    [[ -z "$(ls -A "$work/stopped-$signal")" ]] || fail "A render stopped with $signal left $(ls -A "$work/stopped-$signal")."
done

# A decoded frame that is missing from the staging area surfaces as the
# page's own "cannot be loaded" error, not as a crash with a stack trace.
mkdir "$work/empty"
if node --input-type=module -e '
    import { openFilm } from "./harness/browser.mjs";
    import { getPicture } from "./harness/formats.mjs";
    import { getProfile } from "./harness/profiles.mjs";
    import { readTimeline } from "./harness/timeline.mjs";
    const profile = getProfile("preview");
    const timeline = await readTimeline(process.argv[1], profile);
    try {
      const { browser } = await openFilm(timeline, getPicture(profile, timeline), false, process.argv[2]);
      await browser.close();
      console.log("opened");
    } catch (error) {
      console.log(`render-film: ${error.message}`);
    }
' "$film/footage.json" "$work/empty" > "$work/missing.out" 2> "$work/missing.err"; then
    grep -Fq 'render-film: footage "demo" frame 15 cannot be loaded' "$work/missing.out" ||
        fail "A missing footage frame did not surface as a render-film error: $(cat "$work/missing.out" "$work/missing.err")"
else
    fail "A missing footage frame crashed the command: $(cat "$work/missing.err")"
fi

printf 'not a recording' > "$film/footage/broken.mp4"
credit footage/broken.mp4 "$film/credits.json"
reject_edit '.assets.demo = "footage/broken.mp4"' 'Beat 1 (Recording) footage "demo" cannot be decoded'
reject_edit '.assets.screen = "images/screen.png" | .beats[0].component.footage = "screen"' \
    'Beat 1 (Recording) component device-frame setting "footage" must name an MP4, MOV or WebM recording'
reject_edit '.beats[0].component.footage = "missing"' \
    'Beat 1 (Recording) component device-frame setting "footage" must name one of the timeline'"'"'s assets'
reject_edit '.assets.screen = "images/screen.png" | .beats[0].component.image = "screen"' \
    'Beat 1 (Recording) component device-frame setting "footage" cannot be used together with "image"'
reject_edit '.beats[0].component.start = -1' \
    'Beat 1 (Recording) component device-frame setting "start" must be between 0 and 36000'
reject_edit '.assets.screen = "images/screen.png" | del(.beats[0].component.footage)' \
    'Beat 1 (Recording) component device-frame slot "image or footage" has no asset. The master profile needs one' master

# A recording is an asset like any other: it needs a credit.
jq 'del(.assets[] | select(.path == "footage/demo.mp4"))' "$film/credits.json" > "$film/credits.next"
cp "$film/credits.json" "$film/credits.all"
mv "$film/credits.next" "$film/credits.json"
reject_edit . 'Asset demo is missing from credits.json'
jq '(.assets[] | select(.path == "footage/demo.mp4")) = {path: "footage/demo.mp4", author: "Someone", source: "somewhere", licence: "All rights reserved"}' \
    "$film/credits.all" > "$film/credits.json"
reject_edit . 'Unsupported licence for footage/demo.mp4: All rights reserved'
cp "$film/credits.all" "$film/credits.json"
