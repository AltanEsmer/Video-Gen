#!/bin/bash
set -euo pipefail

cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
cp -R films/esmer-market "$work/film"
node --input-type=module - "$work/film" <<'JS'
import { readFileSync, writeFileSync } from 'node:fs';
const directory = process.argv[2];
const timeline = JSON.parse(readFileSync(directory + '/end-card.json'));
timeline.beats[0].duration = 1 / 30;
writeFileSync(directory + '/one-frame.json', JSON.stringify(timeline));
JS
timeline="$work/film/one-frame.json"
master="$work/master.mp4"
[[ "$(./render-film "$timeline" master "$master")" == "$master" ]]
[[ "$(ffprobe -v error -select_streams v:0 -show_entries stream=codec_name,width,height,r_frame_rate,nb_frames -of csv=p=0 "$master")" == h264,1080,1920,30/1,1 ]]
[[ "$(ffprobe -v error -select_streams a:0 -show_entries stream=start_pts,duration_ts,sample_rate,channels -of csv=p=0 "$master")" == 48000,2,0,1600 ]]
./verify-film "$timeline" master "$master"

preview="$work/preview.mp4"
./render-film "$timeline" preview "$preview"
if ./verify-film "$timeline" master "$preview" > "$work/stdout" 2> "$work/stderr"; then
    echo 'Master verification accepted a preview.' >&2
    exit 1
fi
[[ ! -s "$work/stdout" ]]
grep -q 'Expected 1080 × 1920 master picture' "$work/stderr"

# Fail the external probing tool after encoding has produced a readable file.
real_probe=$(command -v ffprobe)
export real_probe
output="$work/rejected.mp4"
export output
mkdir "$work/bin"
cat > "$work/bin/ffprobe" <<'PROBE'
#!/bin/bash
set -euo pipefail
"$real_probe" "$@" >/dev/null
test ! -e "$output"
echo 'Probe rejected the encoded file.' >&2
exit 43
PROBE
chmod +x "$work/bin/ffprobe"
if PATH="$work/bin:$PATH" ./render-film "$timeline" master "$output" > "$work/stdout" 2> "$work/stderr"; then
    echo 'Render succeeded despite a failed probe.' >&2
    exit 1
fi
[[ ! -e "$output" && ! -s "$work/stdout" ]]
grep -q 'Probe rejected the encoded file' "$work/stderr"
