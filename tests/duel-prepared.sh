#!/bin/bash
set -euo pipefail

cd "$(dirname "$0")/.."
study=concepts/duel
prepared=$1
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
cp "$prepared/timeline.json" "$prepared/guide.json" "$work/"
ln -s "$prepared/performance.blend" "$prepared/guide.wav" "$work/"
expect_rejection() {
    local expected=$1
    shift
    if "$study/render" "$@" preview "$work/should-not-exist.mp4" >"$work/stdout" 2>"$work/error"; then
        exit 1
    fi
    grep -F "$expected" "$work/error"
    [[ ! -s "$work/stdout" && ! -e "$work/should-not-exist.mp4" ]]
}
python3 - "$work" <<'PY'
import json
from pathlib import Path
import sys
work = Path(sys.argv[1])
timeline = json.loads((work / "timeline.json").read_text())
timeline["beats"].insert(0, {"title": "Tiny beat", "motion": "approach", "duration": 1e-14})
(work / "subframe.json").write_text(json.dumps(timeline))
timeline["beats"].pop(0)
timeline["beats"][1]["cue"] += 1
(work / "stale.json").write_text(json.dumps(timeline))
timeline["beats"][1]["cue"] -= 1
timeline["beats"][0]["duration"] = 2.5
timeline["beats"][1]["duration"] = 1.5
(work / "stale-beats.json").write_text(json.dumps(timeline))
PY
expect_rejection "Tiny beat) duration" "$work/subframe.json"
expect_rejection "Saved scene markers do not match timeline" "$work/stale.json"
expect_rejection "Prepared timeline requires four ordered two-second beats" "$work/stale-beats.json"
sed -i '' 's/"frame": 84/"frame": 85/' "$work/guide.json"
expect_rejection "iron_foot_84" "$work/timeline.json"
