#!/bin/bash
set -euo pipefail

cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
audio=concepts/duel/audio
python3 "$audio/mix.py" "$audio/guide.json" "$work/mix.wav"
[[ "$(ffprobe -v error -show_entries stream=sample_rate,channels,duration_ts -of csv=p=0 "$work/mix.wav")" == 48000,2,384000 ]]
ffmpeg -v error -xerror -i "$work/mix.wav" -f null -
python3 "$audio/mix.py" "$audio/guide.json" "$work/revision.wav" --cue clash=69
python3 - "$work" <<'PY'
import array
import pathlib
import sys
import wave

directory = pathlib.Path(sys.argv[1])
def read(name):
    with wave.open(str(directory / name)) as recording:
        return array.array('h', recording.readframes(384000))

original = read('mix.wav')
revision = read('revision.wav')
assert max(map(abs, original)) < 30000
assert all(max(map(abs, original[i:i + 24000])) > 40 for i in range(0, len(original), 24000))
assert original[:240000] == revision[:240000]
assert original[240000:300000] != revision[240000:300000]
PY
if python3 "$audio/mix.py" "$audio/guide.json" "$work/invalid.wav" --cue clash=193; then
    exit 1
fi
[[ ! -e "$work/invalid.wav" ]]
