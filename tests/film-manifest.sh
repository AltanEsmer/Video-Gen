#!/bin/bash
set -euo pipefail

cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

fail() {
    echo "$1" >&2
    exit 1
}

# A film folder outside the repository. Its manifest declares a film under a
# name the shared harness has never seen, drawn by a scene module that only
# this folder holds. The Settle beat is blue here and terracotta in the study.
film="$work/elsewhere/sample film"
mkdir "$work/elsewhere"
cp -R films/motion-study "$film"
sed 's/#a44a33/#2040c0/' films/motion-study/scene.mjs > "$film/own-scene.mjs"
rm "$film/scene.mjs"
manifest="$film/film.json"
cat > "$manifest" <<'JSON'
{
  "films": {
    "sample-film": { "scene": "own-scene.mjs" }
  }
}
JSON
cp "$manifest" "$work/base-manifest.json"
timeline="$film/sample.json"
jq '.film = "sample-film"' films/motion-study/original.json > "$timeline"

still="$work/settle.png"
[[ "$(./render-film "$timeline" preview "$still" --beat 2 --still 0.5)" == "$still" ]] ||
    fail 'A film folder outside the repository did not render a still.'
ffmpeg -nostdin -v error -xerror -i "$still" -vf 'crop=32:32:0:0,scale=1:1,format=rgb24' -f rawvideo "$work/settle.rgb"
read -r red green blue < <(od -An -tu1 "$work/settle.rgb")
if (( blue <= red + 25 || blue <= green + 25 )); then
    fail "The copied film folder was not drawn by its own scene module (corner is $red $green $blue)."
fi

cut="$work/arrive.mp4"
[[ "$(./render-film "$timeline" preview "$cut" --beat 1)" == "$cut" ]] ||
    fail 'A film folder outside the repository did not render a cut.'
[[ "$(./verify-film "$timeline" preview "$cut" --beat 1 2>/dev/null)" == "$cut" ]] ||
    fail 'A film folder outside the repository did not verify its cut.'
