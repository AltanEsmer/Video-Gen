#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
cp -R films/esmer-market "$work/film"
timeline=animatic-v1.json
reject() {
    jq "$1" "$work/film/$timeline" > "$work/film/edit.json"
    if ./render-film "$work/film/edit.json" preview "$work/invalid.png" --still 0 > "$work/out" 2> "$work/err"; then
        echo "Accepted invalid edit $1" >&2
        exit 1
    fi
    [[ ! -s "$work/out" && ! -e "$work/invalid.png" ]]
    grep -Ei "$2" "$work/err"
}
reject 'del(.beats[2])' 'Beat 3.*missing'
reject 'del(.beats[1].motion)' 'Beat 2.*motion'
reject 'del(.beats[0].cues[1])' 'Beat 1.*digits'
reject '.beats[1].cues[1].time = 1.001' 'Beat 2.*produce.*after.*counter'
reject '.beats[2].cues[1].time = 0.1' 'Beat 3.*settle.*after.*plaque'
reject '.beats[0].cues[1].kind = "bed"' 'Beat 1.*digits.*transient'
reject '.beats[0].cues[0].kind = "transient"' 'Beat 1.*score.*bed'
reject '.beats[1].cues[0].kind = "bed"' 'Beat 2.*counter.*transient'
reject '.beats[1].cues[1].kind = "bed"' 'Beat 2.*produce.*transient'
reject '.beats[2].cues[0].kind = "bed"' 'Beat 3.*plaque.*transient'

timeline=cut-v1.json
reject 'del(.beats[0].cues[3].motion)' 'Beat 1.*glide.*motion'
reject '.beats[1].cues[2].motion = {name:"unknown"}' 'Beat 2.*rise.*unknown'
reject '.beats[1].motion = {name:"spring-critical",frequency:0.5}' 'Beat 2.*motion.*finish'
reject '.beats[0].cues[3].motion = {name:"spring-critical",frequency:0.5}' 'Beat 1.*glide.*finish'

reject '.beats[1].cues[1].stagger.delay = -0.01' 'Beat 2.*produce.*delay'
reject '.beats[1].cues[1].stagger.duration = 0' 'Beat 2.*produce.*duration'
reject '.beats[1].cues[1].stagger = {delay:0.1,duration:0.8}' 'Beat 2.*produce.*stagger'

# A timeline edit must change the decoded picture during the movement.
check_motion_edit() {
    local at=$1 edit=$2
    jq "$edit" "$work/film/$timeline" > "$work/film/edit.json"
    for version in cut-v1 edit; do
        ./render-film "$work/film/$version.json" preview "$work/$version-$at.png" --still "$at"
        ffmpeg -v error -i "$work/$version-$at.png" -pix_fmt gray -f rawvideo "$work/$version-$at.gray"
    done
    if cmp -s "$work/cut-v1-$at.gray" "$work/edit-$at.gray"; then
        echo "No visible change at $at seconds for $edit" >&2
        exit 1
    fi
}
check_motion_edit 3 '.beats[0].cues[3].motion = {name:"linear"}'
check_motion_edit 8 '.beats[1].cues[2].motion = {name:"linear"}'
check_motion_edit 6.3 '.beats[1].cues[1].stagger = {delay:0,duration:0.5}'
