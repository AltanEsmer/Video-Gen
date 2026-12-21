# Motion study

This fixture demonstrates the shared motion vocabulary with three abstract beats. The blue beat eases into place, the terracotta beat overshoots and settles, and the final green beat starts each circle in turn. The guides and circles are original geometry.

From the repository root, render to two fresh output paths.

```sh
mkdir -p renders/motion-study
./render-film films/motion-study/original.json preview renders/motion-study/original.mp4
./render-film films/motion-study/revision.json preview renders/motion-study/revision.mp4
open renders/motion-study/{original,revision}.mp4
```

## Name a motion in a timeline

A beat can carry a `motion` object with a `name` and optional numeric settings. For example, `"motion": { "name": "spring-underdamped", "frequency": 2.5, "dampingRatio": 0.35 }` gives a noticeable first overshoot and a smaller second swing. The command rejects unrecognized names, options and out-of-range values before drawing.

| Name | Effect | Settings and defaults |
| --- | --- | --- |
| `linear` | Constant speed | |
| `ease-in-cubic` | Gradual acceleration | |
| `smoothstep` | Ease into and out of a move with zero slope at each end | |
| `ease-out-cubic` | Gradual deceleration | |
| `ease-in-out-cubic` | Gradual acceleration and deceleration | |
| `spring-critical` | Spring that approaches its target without overshooting | `frequency` 0.5–6, default 2 |
| `spring-underdamped` | Spring that swings past its target and settles | `frequency` 0.5–6, default 2. `dampingRatio` 0.1–0.95, default 0.45 |
| `overshoot` | Pass the target once and return to it | `amount` 0–3, default 1.7 |
| `anticipation` | Pull back before moving toward the target | `amount` 0–3, default 1.7 |
| `follow-through` | Continue past the target with a decaying swing | `damping` 1–120, default 6. `frequency` 0–36, default 1.5 |
| `stagger` | Delay successive objects before easing out | `delay` 0–0.45, default 0.15 |

A scene calls `sampleMotion(motion, progress, index)` with beat progress from 0 to 1. The value interpolates a property between its start and target. Springs and overshoot may return values above 1, and anticipation can return values below 0. Frequencies are cycles per beat. Damping and delay are also relative to the beat. For stagger, use a zero-based object index and set the delay so that `index * delay < 1` for every object that should move. Objects whose starts fall outside the beat stay at their start values.

## Timing-only revision

The two JSON files differ in two duration values. The first cut assigns three seconds to Settle and two to Follow. The revision transfers one second from Settle to Follow.

| Cut | Start of Follow | End |
| --- | --- | --- |
| First | Frame 150 (5.000 s) | 7.000 s |
| Revised | Frame 120 (4.000 s) | 7.000 s |

Run `./tests/motion-study.sh` to compare the decoded picture on both sides of each boundary. It checks all four boundary frame samples, both files' 210-frame counts and durations, and the first file's checksum before and after the revision.

I played the two cuts side by side at 30 fps in FFplay, inspected live samples and checked all 210 decoded frame pairs in order. The player reported zero dropped frames. The circles rise smoothly in the blue beat, overshoot then return in the terracotta beat, and start left to right in the green beat. The revised terracotta movement runs faster, and the green stagger gets longer. The green background marks the cut to Follow exactly one second earlier. Both seven-second preview renders finished in under three seconds on the production Mac, including verification.

## Thirty-second fixture

`thirty-seconds.json` names the film `motion-study-long`. The film manifest declares it with the same scene module and `"maxDuration": 30`, so its six five-second beats fill the raised maximum exactly. The `motion-study` film states no maximum and keeps the 15-second default.

```sh
./render-film films/motion-study/thirty-seconds.json preview renders/motion-study/thirty-seconds.mp4
```

Run `./tests/film-duration.sh` to render and verify the 900-frame cut and to check that a timeline one frame past its film's maximum is rejected with the beat that crosses it. The [master profile guide](../../docs/master-profile.md#30-second-preview) records the measured preview render time.

The [sound-cue fixture](../../docs/sound-cues.md#timing-only-sound-revision) moves a picture change and its matching tap together by half a second.
