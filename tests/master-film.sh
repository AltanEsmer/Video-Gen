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
