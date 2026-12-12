#!/usr/bin/env python3
"""Check that each guide impact survives MP4 encoding at its cue frame."""

from array import array
import argparse
import json
from pathlib import Path
import math
from statistics import median
import subprocess
import sys
import tempfile

RATE = 12000
SAMPLES_PER_FRAME = RATE // 24
STUDY = Path(__file__).resolve().parents[1] / "concepts" / "duel"
MIXER = STUDY / "audio" / "mix.py"
sys.dont_write_bytecode = True
sys.path.insert(0, str(STUDY))
from animatic_clock import BASE_CUES, contact_events, contact_frames, cues_from


def require(condition, message):
    if not condition:
        raise ValueError(message)


def decode(path, *, highpass=True):
    output = subprocess.check_output([
        "ffmpeg", "-v", "error", "-i", path, "-vn", "-ac", "1",
        *(["-af", "highpass=f=650"] if highpass else []),
        "-ar", str(RATE), "-f", "s16le", "-",
    ])
    return array("h", output)


def mix(work, name, events, *, highpass=True):
    config = work / f"{name}.json"
    config.write_text(json.dumps(events))
    wav = work / f"{name}.wav"
    subprocess.run([sys.executable, MIXER, config, wav], check=True)
    return decode(wav, highpass=highpass)


def peak(reference, track, target):
    length = min(RATE // 5, len(track) - target, len(reference))
    require(length >= RATE // 100, "Too little decoded audio around the cue.")
    sample_positions = range(0, length, 4)
    reference = [reference[i] for i in sample_positions]
    reference_norm = math.sqrt(sum(x * x for x in reference))
    best = (-1, -1)
    require(reference_norm, "Reference cue is silent.")
    lo = max(0, target - SAMPLES_PER_FRAME)
    hi = min(len(track) - length, target + SAMPLES_PER_FRAME)
    for offset in range(lo, hi + 1):
        segment = [track[offset + i] for i in sample_positions]
        segment_norm = math.sqrt(sum(x * x for x in segment))
        if segment_norm:
            similarity = sum(x * y for x, y in zip(segment, reference)) / (segment_norm * reference_norm)
            best = max(best, (similarity, offset))
    return best


def audible_onset(track, target):
    """Measure the first strong 5 ms RMS transient in the decoded residual."""
    width = RATE // 200

    def rms(offset):
        block = track[offset:offset + width]
        return math.sqrt(sum(x * x for x in block) / width)

    previous = range(max(0, target - RATE // 20), target - width + 1, width)
    floor = median(rms(offset) for offset in previous) if previous else 0
    levels = [(offset, rms(offset)) for offset in range(target, min(len(track) - width + 1,
                                                                  target + RATE // 5), width)]
    require(levels, "No audio around cue frame.")
    threshold = max(12, floor * 3, max(level for _, level in levels) * .6)
    return next((offset - target for offset, level in levels if level >= threshold), None)


def check_sync(folder, movie, timeline, legacy_clash, all_contacts):
    if timeline.is_file() or legacy_clash is None:
        cues = cues_from(timeline)
        if legacy_clash is not None:
            require(cues["clash"] == legacy_clash, "Clash argument conflicts with the saved timeline.")
    else:
        cues = dict(BASE_CUES, clash=legacy_clash)
    expected = contact_frames(cues, all_contacts)
    soundtrack = decode(movie, highpass=not all_contacts)
    require(len(soundtrack) >= 8 * RATE, "Decoded soundtrack is shorter than eight seconds.")
    events = json.loads((folder / "guide.json").read_text())
    indexed = contact_events(events, expected)
    failures = []
    with tempfile.TemporaryDirectory() as output:
        work = Path(output)
        for name, frame in expected.items():
            event = indexed[name]
            # Subtract crowd and unrelated cues so quiet impacts are checked in
            # the delivered mix and not accepted from an isolated stem alone.
            components = [event]
            if all_contacts and (body := indexed.get(f"{name}_body")) is not None:
                require(body["frame"] == frame, f"{body['name']} must match timeline frame {frame}.")
                components.append(body)
            excluded = {e["name"] for e in components}
            no_effect = mix(work, f"minus-{name}", [e for e in events if e["name"] not in excluded], highpass=not all_contacts)
            effect = [a - b for a, b in zip(soundtrack, no_effect)]
            reference = mix(work, f"isolated-{name}", [dict(e, frame=1) for e in components], highpass=not all_contacts)
            target = (frame - 1) * SAMPLES_PER_FRAME
            similarity, offset = peak(reference, effect, target)
            require(offset >= 0 and similarity > .3, f"{name} cannot be identified in the decoded mix ({similarity:.3f}).")
            require(abs(offset - target) <= 50, f"{name} is shifted by {offset - target} samples at {RATE} Hz.")
            report = f"{name} frame {frame}, residual offset {offset - target} samples at {RATE} Hz"
            if all_contacts:
                onset = audible_onset(effect, target)
                if onset is None:
                    failures.append(f"{name} has no audible transient near frame {frame}.")
                    continue
                onset_ms = onset * 1000 / RATE
                if onset >= SAMPLES_PER_FRAME:
                    failures.append(f"{name} has a late audible transient (+{onset_ms:.1f} ms after frame {frame}).")
                    continue
                report += f", strong transient +{onset_ms:.1f} ms"
            print(report)
    require(not failures, " ".join(failures))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("folder", type=Path)
    parser.add_argument("clash_frame", type=int, nargs="?", help="legacy fallback for guides without a saved timeline")
    parser.add_argument("--timeline", type=Path, help="override the default timeline.json beside the cue sheet")
    parser.add_argument("--movie", type=Path, default=Path("animatic.mp4"))
    parser.add_argument("--all-contacts", action="store_true")
    args = parser.parse_args()
    timeline = args.timeline or args.folder / "timeline.json"
    try:
        if args.timeline and not timeline.is_file():
            raise ValueError(f"Missing timeline: {timeline}")
        check_sync(args.folder, args.folder / args.movie, timeline, args.clash_frame, args.all_contacts)
    except (OSError, ValueError, KeyError, TypeError, subprocess.SubprocessError) as error:
        parser.exit(1, f"Audio cue verification failed. {error}\n")


if __name__ == "__main__":
    main()
