# The Final Lap · Production review 02

This local study follows [the approved direction](director-approval.md) for
[the Silverstone brief](https://github.com/AltanEsmer/Video-Gen/issues/9).
The HD film and 4K HDR film use the same timeline. The later cut ties the
steering correction to the car’s heading and the finish cue to the stripe.
The original Director review remains available for comparison.

## What to inspect

| Time | Picture and sound review |
| --- | --- |
| 0–5 s | The front slick turns beside the papaya nose. Surface wear and the contact patch are procedural. |
| 5–10 s | Red leads white and cobalt. The gap closes through several audible shifts. |
| 10–15 s | The trackside view slows near 12.5 seconds. Orange clears white. Check the right-to-left engine sweep. |
| 15–20 s | A visor close-up gives way to the wheel and click at 17.2 seconds. The tyres steer and the view settles as the wheel unwinds. |
| 20–25 s | The two leaders overlap, then orange clears red. Compare the earlier and current frames at 22.25 seconds. |
| 25–30 s | The orange nose meets the stripe at 26.4 seconds. The crowd rises there. The 27-second aerial keeps orange, red and white in order. |

## Standards

The code review found that an edit to the finish cue previously moved only
the audio. A regression test moves the cheer and crossing together from
1.4 to 1.2 seconds within the finish beat. Explicit test failures cover
shell behaviour on macOS. Picture and sound still express the corner path
in different languages. Recheck their alignment when revising the path.

## Spec

The timing and scene order are visible in the rendered cut. The steering
recovery now affects the view beyond the cockpit. The cars, track and
crowds still look computer-generated, particularly during the side-on
pass and aerial. Spectators share a static texture and the fictional
driver’s eyes use a texture on the visor. The study falls short of
photoreal broadcast footage. The engine is synthesized. Critical listening
against authentic reference recordings and a calibrated HDR display review
remain open in [the final review](https://github.com/AltanEsmer/Video-Gen/issues/21).

## Local review package

The local folder under `renders/final-lap/production/review-02` contains
the two MP4s, their JSON timeline, a frame comparison, and the original
style sheets. Open `review.html` to compare the videos and use QuickTime
Player for HDR playback. Rendering the [two profiles](README.md) creates
the MP4s alone. The comparison page is a local review aid.

## Verification

The local exports from the implementation at `06761c2` decoded completely.
Both last 30.000 seconds, with 1,800 uniformly timed frames at 60 fps and
48 kHz stereo AAC. The local `SHA256SUMS` check passed for all ten files.

| Export | Format | SHA-256 prefix |
| --- | --- | --- |
| The-Final-Lap-4K-HDR.mp4 | 3840 × 2160 progressive, HEVC Main 10, 4:2:0, BT.2020 PQ | `c6d2ccc66684` |
| The-Final-Lap-HD.mp4 | 1920 × 1080 progressive, H.264, Rec.709 SDR | `e9b25ae0fc9c` |

The HDR target is BT.2020/D65 at 0.005–1,000 cd/m² with diffuse white at
203 cd/m². The decoded apex frame at 12.5 seconds reached luma code 666,
above the diffuse white code of 573. The master verifier detected all seven
picture cuts, the paddle and crowd cues and the bass decay. The mix measured
−9.7 LUFS integrated and −2.1 dBTP. These measurements describe the file.
The HDR display and listening checks are still pending.

The render, validation, first-cut and launch suites passed, along with
the environment, corner, timeline, shot, HDR sample and full master checks.
Swift formatting, ShellCheck and Git whitespace checks passed.
See [asset origins](treatments.md#asset-provenance-and-review-limits) and
the [driver and audio notes](README.md#replay-the-animatic-and-timing-study).
