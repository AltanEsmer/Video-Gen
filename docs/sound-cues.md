# Sound cues on the frame clock

A beat can carry a `cues` array. Use each cue's `time` in seconds from the
start of its beat. The harness rounds the time to the nearest video frame
once and supplies the absolute `cue.frame` to the scene. Compare it with the
integer draw-context `frame` for discrete picture changes. The same
`cue.frame` starts the sound at the corresponding sample, 1,600 samples per
frame at 30 fps and 48 kHz.

```json
{
  "assets": {
    "music": "audio/bed.flac",
    "tap": "audio/tap.flac"
  },
  "cues": [
    { "id": "bed", "time": 0, "asset": "music", "kind": "bed", "gainDb": -9 },
    { "id": "sign-on", "time": 0.6, "asset": "tap", "kind": "transient", "gainDb": -5 }
  ]
}
```

In this excerpt, `assets` belongs at the timeline root and `cues` belongs on
the beat. Paths are relative to the timeline and must appear in its credits
file. Use `bed` for music or sustained recordings and `transient` for a sharp
sound that synchronizes with a picture event. Trim transient sources so their
strongest sample is in the first 33⅓ ms. Audio cue IDs are unique per timeline. Use a single transient cue per
recording and video frame so each hit can be measured.
`gainDb` defaults to 0 and accepts −60 to +12. Omit `asset` for a picture-only
cue.

The harness adds recordings at the specified gain against a stereo silence
track and trims them at the end of the cut. Beds can extend across beat
boundaries. A selected beat inherits any overlapping sound from earlier beats.
A film with no sound cues still carries a silent stereo track.
Verification measures the integrated loudness and enforces a ceiling of
−1 dBTP on decoded AAC. It isolates each transient using the scheduled mix of the other cues.
The decoded waveform must match near the scheduled onset and gain and
the peak must fall in the intended picture frame. Continued ringing from
an earlier event cannot establish a second onset. Keep a transient clearly
audible over competing recordings. Loudness is reported in LUFS. The appropriate level for the cut
remains a listening decision.

## Bed fades

A bed cue accepts `fadeIn` and `fadeOut` in seconds. Transient cues do not.

```json
{ "id": "bed", "time": 0, "asset": "music", "kind": "bed", "gainDb": -9, "fadeIn": 0.5, "fadeOut": 1.2 }
```

| Setting | Default | Meaning |
| --- | --- | --- |
| `fadeIn` | 0 | Seconds over which the bed rises from silence, starting at its cue. |
| `fadeOut` | 0, or 0.2 for a bed the end of the cut interrupts | Seconds over which the bed falls to silence. The fade finishes where the bed stops: at the end of its recording or at the end of the cut, whichever comes first. |

Both times are zero or positive, and together they cannot be longer than the
bed plays. The level follows a raised cosine, so a fade starts and ends
smoothly.

A bed whose recording runs past the end of the cut would stop on a click.
It receives an automatic fade-out of 0.2 seconds when its cue states no
`fadeOut`. State a `fadeOut` to choose another time, or `0` to keep the hard
stop. A bed whose recording ends with the cut or before it is left as
recorded, so a recording that already carries its own ending is not faded twice.

Fades keep their place in the cut. A selected beat is a window on the full
mix: a bed that plays on into the next beat does not fade at the end of the
selected beat, and a bed from an earlier beat does not fade in again.

Run `./tests/bed-fades.sh` for the fade checks. `./tests/approved-sound.sh`
compares the films that state no fades with a plain mix built by FFmpeg and
shows that their sound is unchanged.

## Loudness target

A film may declare a loudness target in its
[film manifest](harness-design.md#film-manifest), so that the films of a
series play at one level.

```json
{
  "films": {
    "reel": {
      "scene": "scene.mjs",
      "loudness": { "target": -14, "tolerance": 1 }
    }
  }
}
```

| Setting | Range | Meaning |
| --- | --- | --- |
| `target` | −40 to −5 | Integrated loudness of the full cut in LUFS. |
| `tolerance` | above 0, at most 5 | Allowed distance from the target in LU, on either side. |

Both settings are required once `loudness` is present. `render-film` measures
its own mix before publication and `verify-film` measures the MP4 it is given.
A mix outside the tolerance fails with the measured level and nothing is
published:

```text
Integrated loudness -17.9 LUFS is outside the target of -14 LUFS ± 1 LU
```

The harness measures and does not normalize. Bring a mix onto its target by
changing the cues' `gainDb` by the reported difference and rendering to a new
path. The −1 dBTP ceiling still applies, so a recording with strong peaks may
need a lower target or a different master of the recording.

The target belongs to the full cut. A selected beat renders and verifies at
whatever level it has, and `verify-film` reports that the target was not
checked. A film with a target and no sound measures −70 LUFS and fails. A
film that declares no target is held to no level and verifies as before. The
proving reels use −14 LUFS with a tolerance of 1 LU.

Run `./tests/loudness-target.sh` for the target checks.

## Timing-only sound revision

```sh
mkdir -p renders/sound-study
./render-film films/motion-study/audio-original.json preview renders/sound-study/original.mp4
./render-film films/motion-study/audio-revision.json preview renders/sound-study/revision.mp4
./verify-film films/motion-study/audio-revision.json preview renders/sound-study/revision.mp4
./tests/audio-film.sh
```

The revision changes only the tap cue's time from 0.6 to 1.1 seconds. Both
video and audio start at zero and run for 2.000 seconds. The blue background
turns gold and the tap peaks on frame 18 in the first cut and frame 33 in the
revision. The decoded peaks are at samples 28,935 and 52,935. The music bed
remains in place. The decoded mix measured −29.8 LUFS in both cuts and
−11.1 and −12.2 dBTP respectively. The test also rejects a one-frame mismatch,
missing audio and a mix above the peak ceiling.

The fixture uses original stereo synthesis. To recreate the credited audio in
an empty destination, copy `films/motion-study/audio/compose.mjs` there and run
it with Node 24 and FFmpeg.
