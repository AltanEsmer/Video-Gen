#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
cp -R films/esmer-market "$work/film"
reject() {
    jq "$1" "$work/film/animatic-v1.json" > "$work/film/edit.json"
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
