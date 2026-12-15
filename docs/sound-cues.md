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
Verification measures the integrated loudness and enforces a ceiling of
−1 dBTP on decoded AAC. It isolates each transient using the scheduled mix of the other cues.
The decoded waveform must match near the scheduled onset and gain and
the peak must fall in the intended picture frame. Continued ringing from
an earlier event cannot establish a second onset. Keep a transient clearly
audible over competing recordings. Loudness is reported in LUFS. The appropriate level for the cut
remains a listening decision.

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
