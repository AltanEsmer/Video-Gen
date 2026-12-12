#!/usr/bin/env python3
"""Check that each guide impact survives MP4 encoding at its cue frame."""

from array import array
import argparse
import json
from pathlib import Path
import math
import subprocess
import sys
import tempfile

RATE = 12000
SAMPLES_PER_FRAME = RATE // 24
MIXER = Path(__file__).resolve().parents[1] / "concepts" / "duel" / "audio" / "mix.py"


def decode(path):
    output = subprocess.check_output([
        "ffmpeg", "-v", "error", "-i", path, "-vn", "-ac", "1",
        "-af", "highpass=f=650", "-ar", str(RATE), "-f", "s16le", "-",
    ])
    return array("h", output)


def mix(work, name, events):
    config = work / f"{name}.json"
    config.write_text(json.dumps(events))
    wav = work / f"{name}.wav"
    subprocess.run([sys.executable, MIXER, config, wav], check=True)
    return decode(wav)


def peak(reference, track, target):
    sample_positions = range(0, RATE // 5, 4)
    reference = [reference[i] for i in sample_positions]
    reference_norm = math.sqrt(sum(x * x for x in reference))
    best = (-1, None)
    for offset in range(target - SAMPLES_PER_FRAME, target + SAMPLES_PER_FRAME + 1):
        segment = [track[offset + i] for i in sample_positions]
        segment_norm = math.sqrt(sum(x * x for x in segment))
        if segment_norm:
            similarity = sum(x * y for x, y in zip(segment, reference)) / (segment_norm * reference_norm)
            best = max(best, (similarity, offset))
    return best


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("folder", type=Path)
    parser.add_argument("clash_frame", type=int)
    parser.add_argument("--movie", default="animatic.mp4")
    parser.add_argument("--all-contacts", action="store_true")
    args = parser.parse_args()
    expected = {"clash": args.clash_frame, "bash": 116, "knee": 160}
    if args.all_contacts:
        expected.update(zip(
            ("iron_foot_14", "bronze_foot_24", "iron_foot_33", "bronze_foot_44",
             "bronze_foot_66", "iron_foot_84", "iron_foot_108", "iron_foot_118",
             "bronze_foot_126", "iron_foot_126", "bronze_foot_136",
             "iron_foot_142", "bronze_foot_148"),
            (14, 24, 33, 44, 66, 84, 108, 118, 126, 126, 136, 142, 148),
        ))
    soundtrack = decode(args.folder / args.movie)
    events = json.loads((args.folder / "guide.json").read_text())
    with tempfile.TemporaryDirectory() as output:
        work = Path(output)
        for name, frame in expected.items():
            event = next(e for e in events if e["name"] == name)
            assert event["frame"] == frame, (name, event["frame"], frame)
            # Subtract crowd and unrelated cues so quiet impacts can be tested
            # in the delivered mix without accepting an isolated stem alone.
            no_effect = mix(work, f"minus-{name}", [e for e in events if e["name"] != name])
            effect = [a - b for a, b in zip(soundtrack, no_effect)]
            reference = mix(work, f"isolated-{name}", [dict(event, frame=1)])
            target = (frame - 1) * SAMPLES_PER_FRAME
            similarity, offset = peak(reference, effect, target)
            assert offset is not None and similarity > 0.3, (name, similarity)
            print(f"{name} frame {frame}, residual offset {offset - target} samples at {RATE} Hz")
            assert abs(offset - target) <= 50, (name, offset - target)


if __name__ == "__main__":
    main()
