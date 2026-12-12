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
    return {
        name: beat["cue"]
        for (_, _, name, _), beat in zip(BEATS, document["beats"])
        if name
    }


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
