# Esmer Market · Lantern

The creator chose [Lantern](style-frames.md) and [approved the 13-second animatic](reviews/animatic.md) on 15 December 2026. The finished cut keeps the same camera path, Turkish copy, three beat lengths and cue times. It adds wood grain, a pool of light below the sign, a shadow under the counter and a small movement in the leaves as the light reaches the produce. The [credits](credits.json) include the approved trace, local Noto Sans font, original models and the stereo score *After dusk* with four sound effects.

## Reproduce the delivery

Use the [one-time setup](../../README.md#render-the-esmer-market-end-card). From the repository root, render to a fresh destination. The command stages the MP4, verifies its streams, timing and sound and fully decodes it before publishing the local file.

```sh
mkdir -p renders/esmer/replay
./render-film films/esmer-market/cut-v1.json master renders/esmer/replay/lantern.mp4
```

[The approved timeline](cut-v1.json) gives the sign 3.5 seconds, the aisle 4.5 seconds and the close 5 seconds. The last 103 frames give the message 3.43 seconds of stillness. To iterate, use the same timeline with the preview profile and a different path.

```sh
./render-film films/esmer-market/cut-v1.json preview renders/esmer/replay/lantern-preview.mp4
```

## Timing proof

The [comparison timeline](cut-v2.json) changes only the opening `digits` cue from 0.5 to 0.4 seconds. The sign and its relay sound move three frames earlier, from frame 15 to 12. This is a separate timing test. Use the first timeline for delivery.

```sh
./render-film films/esmer-market/cut-v2.json master renders/esmer/replay/earlier-switch.mp4
./verify-film films/esmer-market/cut-v1.json master renders/esmer/replay/lantern.mp4
./verify-film films/esmer-market/cut-v2.json master renders/esmer/replay/earlier-switch.mp4
```

## Local verification

Both masters were rendered on the same Mac from `ddb63f4`. Each has 390 vertical frames at 1080 × 1920, 30 fps, SDR BT.709 H.264 and a 48 kHz stereo AAC track. Picture and sound start at zero and end at 13 seconds. The preview took 29.725 seconds. The two master jobs ran concurrently, including staged verification.

| Output in `renders/esmer/50/` | Elapsed | Switch | Counter | Produce | Logo | Integrated | True peak |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| `esmer-market-lantern.mp4` | 382.18 s | 15 | 135 | 180 | 255 | −19.7 LUFS | −5.3 dBTP |
| `timing-proof.mp4` | 386.94 s | 12 | 135 | 180 | 255 | −19.7 LUFS | −5.3 dBTP |

The decoded switch peaked at samples 24,123 and 19,323 respectively. At frame 14 the mean brightness of the sign band had risen to 53.08 in the early version and was still 21.41 in the approved version, measured in 8-bit grayscale after scaling to 108 × 192. The other three peaks stayed at samples 216,110, 288,504 and 408,346. Both master files passed the standalone verifier too.

## Motion and sync checks after code review

The cut exposes the camera’s approach and return as `smoothstep` motions on the `glide` and `rise` cues. The `produce` cue carries a follow-through motion and a stagger. Its delay and duration are fractions of the time from the produce accent to the return move. The ninth leaf must finish by the return. Editing a camera ramp that cannot reach its endpoint, or marking a synchronized accent as a music bed, now fails before rendering.

The preview samples the first glimmer on the switch frame, approximating the master’s three shutter samples. The corrected preview took 31.06 seconds including verification. The original animatic and its guide audio remain available. At `0cf170f` both delivered files passed verification against the updated timelines. Master stills at frames 15, 45, 93, 105, 115, 189, 228, 240, 264 and 323 were byte-identical to the stills from the render revision. The comparison covered ten frames. The full exports above came from `ddb63f4`.

## Review

The [independent look review](reviews/cut.md) passed all five criteria. Watch the master muted on a phone to check the hours and directions, then play it with sound to judge the music and accents. The creator’s verdict is tracked in [#50](https://github.com/AltanEsmer/Video-Gen/issues/50). The film stays local.
