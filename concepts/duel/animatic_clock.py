"""Map performance and sound cues while keeping all four beat boundaries fixed."""

import json
from pathlib import Path

BEATS = (
    ("Approach", "approach", None, range(1, 49)),
    ("Sword meets shield", "block", "clash", range(49, 97)),
    ("Shield reversal", "reversal", "bash", range(97, 145)),
    ("Kneeling finish", "finish", "knee", range(145, 193)),
)
BASE_CUES = {"clash": 76, "bash": 116, "knee": 160}


def cues_from(timeline):
    document = json.loads(Path(timeline).read_text())
    beats = document["beats"]
    expected = [(motion, 2) for _, motion, _, _ in BEATS]
    if [(beat["motion"], beat["duration"]) for beat in beats] != expected:
        raise ValueError("Prepared timeline requires four ordered two-second beats.")
    cues = {}
    for beat, (_, motion, name, frames) in zip(beats, BEATS):
        if name is None:
            if "cue" in beat:
                raise ValueError(f"{motion} has no contact cue.")
            continue
        frame = beat.get("cue")
        if type(frame) is not int or frame not in frames:
            raise ValueError(f"{name} must fall within frames {frames.start}–{frames.stop - 1}.")
        cues[name] = frame
    return cues


def marks(bronze):
    if bronze:
        return [[(1,-1.72),(11,-1.72),(24,-1.225),(114,-1.225),(126,-1.506),
                 (135,-1.506),(148,-1.818)],
                [(1,-1.21),(32,-1.21),(44,-.783),(54,-.783),(66,-.583),
                 (120,-.583),(136,-1.02)]]
    return [[(1,-1.626),(20,-1.626),(33,-1.197),(77,-1.197),(84,-1.245),
             (99,-1.245),(118,-.608),(130,-.608),(142,-.414)],
            [(1,-1.186),(3,-1.186),(14,-.793),(96,-.793),(108,-.343),
             (116,-.343),(126,.033)]]


def contact_frames(cues, all_contacts=False):
    expected = cues.copy()
    if all_contacts:
        for bronze, actor in ((False, "iron"), (True, "bronze")):
            frames = {
                frame for path in marks(bronze)
                for (_, start), (frame, end) in zip(path, path[1:])
                if start != end
            }
            for frame in sorted(frames):
                expected[f"{actor}_foot_{frame}"] = revised_frame(frame, cues)
    return expected


def contact_events(events, expected):
    by_name = {}
    for event in events:
        name, frame = event["name"], event["frame"]
        if name in by_name:
            raise ValueError(f"Duplicate sound cue {name}.")
        if type(frame) is not int or not 1 <= frame <= 192:
            raise ValueError(f"{name} must fall within frames 1–192.")
        by_name[name] = event
    for name, frame in expected.items():
        event = by_name.get(name)
        if event is None or event["frame"] != frame:
            raise ValueError(f"Sound cue {name} must match timeline frame {frame}.")
    return by_name


def _map(frame, source, target):
    for (a, b), (u, v) in zip(zip(source, source[1:]), zip(target, target[1:])):
        if frame <= b:
            return u + (frame - a) * (v - u) / (b - a)
    return target[-1]


def knots(cues, anchors):
    first, block, reversal, finish, end = anchors
    return [first, block, cues["clash"], reversal, cues["bash"], finish, cues["knee"], end]


def anchor_frames(cues):
    # A cue placed on the first frame of a beat needs a distinct control
    # point. Use the preceding frame as the fixed anchor in that case.
    block = 48 if cues["clash"] == 49 else 49
    reversal = 96 if cues["bash"] == 97 else 97
    finish = 144 if cues["knee"] == 145 else 145
    end = 193 if cues["knee"] == 192 else 192
    return 1, block, reversal, finish, end


def base_frame(frame, cues):
    anchors = anchor_frames(cues)
    return _map(frame, knots(cues, anchors), knots(BASE_CUES, anchors))


def revised_frame(frame, cues):
    anchors = anchor_frames(cues)
    return min(192, round(_map(frame, knots(BASE_CUES, anchors), knots(cues, anchors))))
