#!/bin/bash
set -euo pipefail

cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
for direction in lantern enamel; do
    for beat in 1 2 3; do
        still="$work/$direction-$beat.png"
        printed_path=$(./render-film "films/esmer-market/style-$direction.json" preview "$still" --beat "$beat" --still 0.25)
        [[ "$printed_path" == "$still" ]]
        [[ "$(ffprobe -v error -show_entries stream=codec_name,width,height -of csv=p=0 "$still")" == png,720,1280 ]]
        ffmpeg -nostdin -v error -xerror -i "$still" -f null -
    done
    [[ "$(shasum "$work/$direction-"{1,2,3}.png | cut -d ' ' -f1 | sort -u | wc -l | tr -d ' ')" == 3 ]]
done
for beat in 1 2 3; do
    if cmp -s "$work/lantern-$beat.png" "$work/enamel-$beat.png"; then
        echo "The directions produced identical stills for beat $beat." >&2
        exit 1
    fi
done

# A single on-screen line can override the heading while the hours use their default.
cp -R films/esmer-market "$work/film"
jq '.beats[0].text = ["Her gece"]' "$work/film/style-lantern.json" > "$work/film/partial.json"
partial="$work/partial.png"
[[ "$(./render-film "$work/film/partial.json" preview "$partial" --beat 1 --still 0.25)" == "$partial" ]]
ffmpeg -nostdin -v error -xerror -i "$partial" -f null -
