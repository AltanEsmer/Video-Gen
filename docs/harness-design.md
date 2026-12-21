# Video-Gen harness design

The harness is the tools, stages and review gates in which the agent works as designer and producer to turn a brief into a cut. Esmer Market is the first film through the new workflow. It is a 12–15 second vertical film with three beats and Director review.

## Production stages

1. **Brief** — Record audience, promise, duration, delivery and review mode.
2. **Reference board** — Collect links to motion work with notes on decisions that could inform this film.
3. **Style frames** — Render key moments in two or three directions for Director review.
4. **Look review** — Give a fresh high-effort reviewer the brief, the reference board and the rendered output. Resolve failures or bring remaining issues to the creator after two send-backs. In Director mode, ask the creator to choose the direction.
5. **Animatic** — Render a timed draft with guide sound. Use the preview profile for the full sequence.
6. **Creator timing approval** — Record approval or requested changes before full production in Director mode.
7. **Cut** — Produce the film using the approved timing and direction. In Autonomous mode, the creator first sees the cut. In Studio mode, the creator also reviews each scene during production.
8. **Look review** — Repeat the independent review with stills and motion contact sheets.
9. **File verification** — Verify the staged output and fully decode it before publication to its local path. Report automated checks separately from viewing and listening checks.

Keep the brief, reference board, film manifest, timelines, scene modules, assets, credits and review records in the film folder. Track one issue per stage and keep any fixes in their stage's issue.

## Series

A series is several films in one look, kept in one film folder. It shares one brief, one reference board and one brand kit. Each film adds its own promise, copy, timeline, assets, credits and review records.

1. **First film** — Use Director mode. The creator chooses the direction after the style-frame review and approves the animatic timing. The chosen direction is saved as the series brand kit.
2. **Later films in the approved look** — Use Autonomous mode under [ADR 0004](adr/0004-choose-how-to-review-a-film.md). The creator first sees the finished cut.

Every film passes its own look review under [ADR 0007](adr/0007-require-an-independent-look-review.md) and its own file verification, whichever mode it uses. The stages and gates stay the same. Only the mode changes.

## Timeline and render

A saved JSON timeline holds ordered beats, durations, on-screen text, motion choices and relative cue times. Picture and audio cues use the same fixed clock. Save a timing-only revision as new JSON and render it to a separate path so both cuts remain available.

One local command validates the timeline and checks assets before drawing. Headless Chromium captures three.js frames against the fixed clock. The preview is 720 × 1280 and the master is 1080 × 1920. They share framing and timing and use 30 fps SDR H.264 with 48 kHz stereo AAC. Use original, CC0 or CC BY assets and credit third-party files. Blender may prepare assets for local use.

Render and inspect one beat before expanding the film. Measure a full preview against the two-minute budget and the master against twenty minutes. Confirm a timing edit with a second render. Keep visual quality and the creator's verdict as separate acceptance checks.

## Film manifest

Each film folder holds a film manifest named `film.json` beside its timelines. It declares the films in that folder by name. A timeline names one of them in its `film` field, and the command reads the manifest from the timeline's own folder. Adding a film means adding files to its folder. The shared harness names no film. [ADR 0008](adr/0008-build-films-from-a-manifest-a-kit-and-a-brand-kit.md) records the decision.

```json
{
  "films": {
    "esmer-market-cut": {
      "scene": "cut.mjs",
      "validation": "validate-cut.mjs",
      "requiredAssets": ["logo", "fontLatin", "fontLatinExtended"]
    }
  }
}
```

| Setting | Required | Meaning |
| --- | --- | --- |
| `scene` | Yes | The scene module that draws the film. |
| `validation` | No | A module with the film's own timeline rules. |
| `requiredAssets` | No | Asset names that every timeline of the film must list. The default is none. |
| `maxDuration` | No | The longest a timeline of the film may run, in seconds. The default is 15 and the ceiling is 60. |
| `loudness` | No | The [loudness target](sound-cues.md#loudness-target) of the full cut: `target` in LUFS and `tolerance` in LU. The default is no target. |

Module paths are relative to the film folder and must resolve to files inside it, also when reached through a link. Before drawing, the command rejects a timeline that names an undeclared film, a module outside the folder and a setting it does not know. Each error names the film.

A validation module exports `validate(beats, { sampleMotion, validateMotion })`. It receives the checked beats with their resolved cue frames and throws an error that names the beat. The harness passes in the two functions of its motion vocabulary, so the module imports nothing from outside the film folder.

The film folder is served to the browser from wherever it is on disk, so a copied folder renders with its own scene modules. A scene module imports the shared view code as `/harness/view/…` and three.js as `three`.

A timeline that runs past its film's maximum is rejected before drawing. The error names the beat that crosses it, for example `Beat 6 (Rest) makes the timeline longer than 30 seconds`. A manifest that asks for more than 60 seconds is rejected too. The [long motion study](../films/motion-study/README.md#thirty-second-fixture) raises its maximum to 30 seconds.

Run `./tests/film-manifest.sh` for the manifest checks and `./tests/film-duration.sh` for the maximum duration.

## First acceptance test

The original Swift renderer and *From Brief to Video* are a frozen fixture. Use their existing command and tests to keep this baseline reproducible.

Use *From Brief to Video* for both cuts.

| Beat | First cut | Revised cut |
| --- | ---: | ---: |
| Write | 3 seconds | 3 seconds |
| Animate | 4 seconds | 3 seconds |
| Export | 3 seconds | 4 seconds |
| Total | 10 seconds | 10 seconds |

- **Before rendering** — Verify that every beat has a title, a positive duration, and a supported motion. Reject invalid timelines with an error that identifies the beat and the issue.
- **After rendering** — Use ffprobe to verify a 1280 × 720 video stream, a 10-second duration, and the absence of an audio stream. Check that the MP4 decodes successfully.
- **During review** — Watch both cuts. Check that the titles are readable, the transitions work, and Export starts one second earlier in the revision while the video ends at the same time. Keep both timelines and both MP4s for this comparison.
