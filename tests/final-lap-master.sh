#!/bin/bash
set -euo pipefail

fail() { printf '%s\n' "$*" >&2; exit 1; }

# Resolve caller-relative output before changing directory.
if [[ $# == 2 && "$1" == --verify ]]; then
    movie=$2
    [[ "$movie" == /* ]] || movie="$PWD/$movie"
elif [[ $# != 1 || "$1" != --profiles ]]; then
    fail "Usage: $0 --profiles | --verify MASTER.mp4"
fi

cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
study=./concepts/final-lap/render

check_profiles() {
    for profile in master hd; do
        if "$study" "$work/no-timeline.json" "$profile" "$work/$profile.mp4" >"$work/stdout" 2>"$work/stderr"; then
            fail "Expected $profile to reject a missing timeline."
        fi
        grep -Fq 'Missing or unreadable timeline' "$work/stderr" ||
            { cat "$work/stderr" >&2; fail "Missing timeline diagnostic for $profile."; }
        [[ ! -s "$work/stdout" && ! -e "$work/$profile.mp4" ]] ||
            fail "$profile created output for invalid input."
    done
}

if [[ "$1" == --profiles ]]; then
    check_profiles
    echo 'Verified the master and hd profile entry points.'
    exit 0
fi

[[ -f "$movie" && -r "$movie" ]] || fail "Missing or unreadable master: $movie"
streams=$(ffprobe -v error -show_entries stream=codec_type -of csv=p=0 "$movie") ||
    fail "Could not read the master: $movie"
[[ "$streams" == $'video\naudio' ]] || fail "Expected one video stream followed by one audio stream."
picture=$(ffprobe -v error -select_streams v \
    -show_entries stream=codec_name,profile,width,height,sample_aspect_ratio,field_order,pix_fmt,color_range,color_space,color_transfer,color_primaries,r_frame_rate,avg_frame_rate,start_time,duration,nb_frames \
    -of csv=p=0 "$movie") || fail "Could not read picture properties."
[[ "$picture" == "hevc,Main 10,3840,2160,1:1,yuv420p10le,tv,bt2020nc,smpte2084,bt2020,progressive,60/1,60/1,0.000000,30.000000,1800" ]] ||
    fail "Unexpected master picture format: $picture"
sound=$(ffprobe -v error -select_streams a \
    -show_entries stream=codec_name,sample_rate,channels,start_time,duration -of csv=p=0 "$movie") ||
    fail "Could not read sound properties."
[[ "$sound" == aac,48000,2,0.000000,30.000000 ]] || fail "Unexpected master sound format: $sound"
ffprobe -v error -select_streams v -read_intervals '%+#1' -show_frames \
    -show_entries frame_side_data=side_data_type,min_luminance,max_luminance \
    -of csv=p=0 "$movie" >"$work/mastering.csv" || fail "Could not read mastering metadata."
grep -Fq 'Mastering display metadata,50/10000,10000000/10000' "$work/mastering.csv" ||
    fail "Expected 0.005–1,000 cd/m² mastering metadata."

# Sort presentation timestamps because H.265 packets can be in decoding order.
time_base=$(ffprobe -v error -select_streams v -show_entries stream=time_base -of csv=p=0 "$movie") ||
    fail "Could not read picture time base."
ffprobe -v error -select_streams v -show_entries packet=pts,duration -of csv=p=0 "$movie" |
    LC_ALL=C sort -t, -k1,1n >"$work/video-packets.csv" || fail "Could not read picture timestamps."
awk -F, -v base="$time_base" '
    BEGIN {
        split(base, ratio, "/")
        if (ratio[1] != 1 || ratio[2] <= 0 || ratio[2] % 60 != 0) exit 1
        frame = ratio[2] / 60
    }
    NF != 2 || $1 !~ /^[0-9]+$/ || $2 !~ /^[0-9]+$/ || $1 != (NR-1)*frame || $2 != frame { exit 1 }
    END { if (NR != 1800) exit 1 }
' "$work/video-packets.csv" || fail "Expected 1,800 uniformly spaced picture timestamps at 60 fps."

ffmpeg -nostdin -v error -xerror -i "$movie" -map 0:v:0 -map 0:a:0 -f null - ||
    fail "The master did not fully decode."
ffmpeg -nostdin -hide_banner -nostats -xerror -i "$movie" -vn \
    -af 'silencedetect=n=-55dB:d=0.10,ebur128=peak=true:framelog=verbose' -f null - \
    2>"$work/audio.log" || fail "Could not measure the decoded mix."
if grep -Fq 'silence_start:' "$work/audio.log"; then
    grep -F 'silence_' "$work/audio.log" >&2
    fail "Unexpected sustained silence in the master."
fi
awk '/^    I:/ { loudness = $2 } /^    Peak:/ { peak = $2 }
    END {
        print "Audio loudness " loudness " LUFS, true peak " peak " dBFS"
        exit !(loudness ~ /^-?[0-9]+\.[0-9]+$/ && loudness > -35 &&
            peak ~ /^-?[0-9]+\.[0-9]+$/ && peak < 0)
    }' "$work/audio.log" || fail "Expected audible audio without true-peak clipping."

check_cut() {
    local start=$1 expected=$2 display=$3
    ffmpeg -nostdin -hide_banner -nostats -xerror -ss "$start" -i "$movie" -an \
        -t 0.25 -vf 'scdet=t=4' -f null - 2>"$work/cut.log" ||
        fail "Could not decode the picture around $display."
    awk -v expected="$expected" '
        /lavfi.scd.time:/ && $NF >= expected-0.009 && $NF <= expected+0.009 { found = 1 }
        END { exit !found }
    ' "$work/cut.log" || fail "Expected a visible cut at $display."
}
for second in 5 10 15 20 25; do
    start=$(awk -v t="$second" 'BEGIN { printf "%.1f", t-0.1 }')
    check_cut "$start" 0.1 "${second}.000 seconds"
done
check_cut 17.1 0.1 '17.200 seconds (visor to wheel)'
check_cut 26.9 0.1 '27.000 seconds (finish to aerial)'

cue_level() {
    ffmpeg -nostdin -hide_banner -nostats -xerror -ss "$1" -i "$movie" -vn \
        -af "atrim=duration=0.016667,$2,volumedetect" -f null - 2>"$work/cue.log" || return 1
    awk '/mean_volume:/ { print $(NF-1) }' "$work/cue.log"
}
click=$(cue_level 17.200000 'bandpass=f=3200:t=h:w=160') || fail "Could not measure the paddle click."
pre_click=$(cue_level 17.175000 'bandpass=f=3200:t=h:w=160') || fail "Could not measure audio before the click."
crowd=$(cue_level 26.400000 'highpass=f=1700') || fail "Could not measure the finish cheer."
pre_crowd=$(cue_level 26.383333 'highpass=f=1700') || fail "Could not measure audio before the cheer."
bass=$(cue_level 28.650000 'lowpass=f=75') || fail "Could not measure the bass note."
tail=$(cue_level 29.930000 'lowpass=f=75') || fail "Could not measure the bass decay."
awk -v click="$click" -v pre_click="$pre_click" -v crowd="$crowd" -v pre_crowd="$pre_crowd" \
    -v bass="$bass" -v tail="$tail" 'BEGIN {
        exit !(click != "" && pre_click != "" && crowd != "" && pre_crowd != "" &&
            bass != "" && tail != "" && click-pre_click > 12 && crowd-pre_crowd > 4 && bass-tail > 10)
    }' || fail "Expected the paddle click at 17.2 seconds, the finish cheer at 26.4 seconds and bass decay."

# The Stowe apex should retain encoded highlights above neutral 203 cd/m² white.
peak=$(ffmpeg -nostdin -v error -xerror -ss 12.5 -i "$movie" -an \
    -vf 'signalstats,metadata=print:key=lavfi.signalstats.YMAX:file=-' -frames:v 1 -f null - |
    awk -F= '/lavfi.signalstats.YMAX=/ && !seen++ { print $2 }') || fail "Could not measure decoded HDR highlights."
[[ "$peak" =~ ^[0-9]+$ && "$peak" -gt 573 ]] ||
    fail "Expected highlight headroom in the decoded HDR apex frame, got '$peak'."
printf 'Verified 1,800 frames at 60 fps, six beat windows, HDR highlights and synchronized stereo cues.\n'
