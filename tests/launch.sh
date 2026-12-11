#!/bin/bash
set -euo pipefail

cd "$(dirname "$0")/.."
if concepts/launch/preview nonexistent 2>/dev/null; then
    echo "Expected an unsupported look to fail." >&2
    exit 1
fi
dest=$(concepts/launch/preview | tail -1)
movie="$dest/animatic.mp4"
[[ "$(ffprobe -v error -show_entries stream=codec_type,width,height,r_frame_rate,duration,nb_frames -of csv=p=0 "$movie")" == video,1280,720,24/1,30.000000,720 ]]
for look in afterglow ink signal; do
    [[ "$(ffprobe -v error -show_entries stream=width,height -of csv=p=0 "$dest/$look.png")" == 1920,1080 ]]
done
ffmpeg -nostdin -v error -xerror -i "$movie" -f null -
printf 'Verified launch preview in %s\n' "$dest"
