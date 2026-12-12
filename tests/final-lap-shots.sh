#!/bin/bash
set -euo pipefail

cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
shots=(tyre cockpit corner driver pass finish)
if (( $# )); then shots=("$@"); fi
for shot in "${shots[@]}"; do
    movie="$work/$shot.mp4"
    [[ "$(concepts/final-lap/render concepts/final-lap/animatic.json "$shot" "$movie")" == "$movie" ]] || exit 1
    [[ "$(ffprobe -v error -select_streams v -show_entries stream=width,height,r_frame_rate,nb_frames,duration -of csv=p=0 "$movie")" == 1280,720,60/1,5.000000,300 ]] || exit 1
    [[ "$(ffprobe -v error -select_streams a -show_entries stream=sample_rate,channels,duration -of csv=p=0 "$movie")" == 48000,2,5.000000 ]] || exit 1
    if [[ "$shot" == cockpit ]]; then
        # The first upshift drops engine power and returns with a short ignition transient.
        level() {
            ffmpeg -nostdin -hide_banner -ss "$1" -i "$movie" -vn \
                -af "atrim=duration=0.024,bandpass=f=$2:t=h:w=$3,volumedetect" -f null - 2>&1 |
                awk '/mean_volume:/ {print $(NF-1)}'
        }
        loaded=$(level 0.650 490 430)
        dipping=$(level 0.752 490 430)
        air=$(level 0.650 5100 900)
        ignition=$(level 0.784 5100 900)
        awk -v loaded="$loaded" -v dipping="$dipping" -v air="$air" -v ignition="$ignition" \
            'BEGIN { exit !(loaded != "" && dipping != "" && air != "" && ignition != "" &&
                           loaded-dipping > 3 && ignition-air > 3) }' ||
            { echo "Expected an audible ignition cut and recovery during the first cockpit shift." >&2; exit 1; }
    fi
    if [[ "$shot" == driver ]]; then
        cue_level() {
            ffmpeg -nostdin -hide_banner -ss "$1" -i "$movie" -vn \
                -af "atrim=duration=0.016667,bandpass=f=$2:t=h:w=$3,volumedetect" -f null - 2>&1 |
                awk '/mean_volume:/ {print $(NF-1)}'
        }
        click=$(cue_level 2.2 3200 160)
        before_click=$(cue_level 2.175 3200 160)
        radio=$(cue_level 2.56 1850 130)
        after_radio=$(cue_level 2.96 1850 130)
        awk -v click="$click" -v before="$before_click" -v radio="$radio" -v after="$after_radio" \
            'BEGIN { exit !(click != "" && before != "" && radio != "" && after != "" &&
                           click-before > 12 && radio-after > 7) }' ||
            { echo "Expected a synchronized paddle click and a short radio squelch." >&2; exit 1; }
    fi
    if [[ "$shot" == finish ]]; then
        # The crowd enters with the winning nose at 1.4 seconds, on frame 84.
        # Isolate clapping from the lower engine tones and compare entire frame windows.
        finish_level() {
            ffmpeg -nostdin -hide_banner -ss "$1" -i "$movie" -vn \
                -af "atrim=duration=0.016667,$2,volumedetect" -f null - 2>&1 |
                awk '/mean_volume:/ {print $(NF-1)}'
        }
        before=$(finish_level 1.383333 'highpass=f=1700')
        at_stripe=$(finish_level 1.400000 'highpass=f=1700')
        bass_note=$(finish_level 3.65 'lowpass=f=75')
        bass_tail=$(finish_level 4.93 'lowpass=f=75')
        sed 's/"crowd": 1.4/"crowd": 1.2/' concepts/final-lap/animatic.json > "$work/finish-revision.json"
        revised="$work/finish-revision.mp4"
        [[ "$(concepts/final-lap/render "$work/finish-revision.json" finish "$revised")" == "$revised" ]] || exit 1
        finish_frame_similarity() {
            ffmpeg -nostdin -hide_banner -ss "$1" -i "$movie" -ss 1.2 -i "$revised" \
                -filter_complex '[0:v][1:v]ssim' -an -frames:v 1 -f null - 2>&1 |
                awk -F 'All:' '/All:/ { print $2 + 0 }'
        }
        revised_same_time=$(finish_frame_similarity 1.2)
        revised_at_stripe=$(finish_frame_similarity 1.4)
        awk -v same="$revised_same_time" -v crossing="$revised_at_stripe" \
            'BEGIN { exit !(same != "" && crossing != "" && crossing > same + 0.06) }' ||
            { echo "Expected the revised winning frame to move with the crowd cue." >&2; exit 1; }
        revised_before=$(ffmpeg -nostdin -hide_banner -ss 1.183333 -i "$revised" -vn \
            -af 'atrim=duration=0.016667,highpass=f=1700,volumedetect' -f null - 2>&1 |
            awk '/mean_volume:/ {print $(NF-1)}')
        revised_crowd=$(ffmpeg -nostdin -hide_banner -ss 1.2 -i "$revised" -vn \
            -af 'atrim=duration=0.016667,highpass=f=1700,volumedetect' -f null - 2>&1 |
            awk '/mean_volume:/ {print $(NF-1)}')
        awk -v before="$revised_before" -v at="$revised_crowd" \
            'BEGIN { exit !(before != "" && at != "" && at-before > 4) }' ||
            { echo "Expected the crowd to move to the revised winning frame." >&2; exit 1; }

        awk -v before="$before" -v at="$at_stripe" -v bass="$bass_note" -v tail="$bass_tail" \
            'BEGIN { exit !(before != "" && at != "" && bass != "" && tail != "" &&
                           at-before > 4 && bass-tail > 10) }' ||
            { echo "Expected the crowd on the winning frame and a decaying bass note." >&2; exit 1; }
    fi
    echo "Verified $shot"
done
