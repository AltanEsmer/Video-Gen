# Video-Gen

Video-Gen turns a brief into motion graphics and stylized 3D films on macOS. Astra 6.3 authors editable timelines in Codex. The harness combines local three.js rendering with creative stages and independent look reviews. Esmer Market is the proving film for the new workflow.

## Esmer Market

The [Director brief](films/esmer-market/brief.md) and [reference board](films/esmer-market/references.md) guide the three-beat vertical film. Follow the [style-frame instructions](films/esmer-market/style-frames.md) to render the two directions and their comparison. The [look review](films/esmer-market/reviews/style-frames.md) records the stills reviewed and remaining limits.

The creator chose Lantern and approved the timing of the [13-second animatic](films/esmer-market/reviews/animatic.md).

The [finished cut](films/esmer-market/cut.md) passed its [independent look review](films/esmer-market/reviews/cut.md). After the [one-time setup](#render-the-esmer-market-end-card), use a fresh path for each local render.

```sh
mkdir -p renders && ./render-film films/esmer-market/cut-v1.json master renders/esmer-market.mp4
```

## Original fixture

*From Brief to Video* is the frozen Swift fixture.

![Write, Animate and Export in the first cut](examples/first-cut.jpg)

[Download *From Brief to Video*](https://raw.githubusercontent.com/AltanEsmer/Video-Gen/main/examples/from-brief-to-video.mp4) · 10 seconds · 720p · silent

## Director studies

[Video-Gen launch](concepts/launch/README.md) is a 30-second Director-mode study with a 3D alpine sunrise and original stereo score. The revised 1080p cut is ready for creative review. Autonomous and Studio modes offer different review points for other briefs.

[The Final Lap](concepts/final-lap/README.md) is a 30-second Silverstone study in Director mode. The [4K HDR and HD review](concepts/final-lap/production-review.md) records the verified exports and remaining gaps in realism.

## Start here

- Read the [scope](docs/scope.md) for the agreed constraints and the [harness design](docs/harness-design.md) for the build order and acceptance checks.
- See the [glossary](GLOSSARY.md) for project terms and [AGENTS.md](AGENTS.md) for instructions when working on the harness.

## Accepted decisions

1. [Save editable timelines separately from rendering](docs/adr/0001-save-timelines-separately-from-rendering.md)
2. [Use Astra 6.3 for authoring and render locally on macOS](docs/adr/0002-render-locally-on-macos.md)
3. [Prove revisions with one timing change](docs/adr/0003-verify-a-timing-only-revision.md)
4. [Choose a review mode for each film](docs/adr/0004-choose-how-to-review-a-film.md)
5. [Render new films with three.js](docs/adr/0005-render-new-films-with-three-js.md)
6. [Use original and freely licensed assets](docs/adr/0006-use-original-and-freely-licensed-assets.md)
7. [Require an independent look review](docs/adr/0007-require-an-independent-look-review.md)
8. [Build films from a manifest, a kit and a brand kit](docs/adr/0008-build-films-from-a-manifest-a-kit-and-a-brand-kit.md)

## Render the Esmer Market end card

Install Node 24, FFmpeg and ffprobe. Set up the pinned three.js and Playwright
dependencies once from the repository root. Chromium is pinned by Playwright.

```sh
npm ci
npx playwright install chromium
```

Later renders work offline. Run the command with a timeline, a profile and a
fresh output path in an existing directory.

```sh
mkdir -p renders
./render-film films/esmer-market/end-card.json preview renders/end-card.mp4
./render-film films/esmer-market/end-card.json preview renders/end-card.png --still 1.125
./render-film films/esmer-market/end-card.json preview --live
```

In the live view, enter the time in seconds to inspect that exact position on
the clock. Close the window to end the session. Add `--beat 1` to render only
the first beat, or combine it with `--still` to measure the still time from that
beat's start. Beat numbers start at 1. Add `--guides` to a still to draw the
[safe area](docs/harness-design.md#safe-area) over it for a look review.

The end card is a harness test. Its timeline names the film and lists the
beats in order with a `title`, `duration` in seconds and optional on-screen
`text`. The [film manifest](docs/harness-design.md#film-manifest) in the same
folder declares that film with its scene module, so a new film needs no change
to the shared harness. Beat durations round to whole frames. Asset paths are relative to the
timeline. The scene module reads the frame clock supplied by the harness. It
keeps all artwork and drawing choices in the film folder.

The preview is 720 × 1280 at 30 fps with H.264 video and a 48 kHz stereo AAC
track. A film that declares other [formats](docs/harness-design.md#formats)
also renders at 4:5, 1:1 or 16:9 with `--format`. The end-card fixture has no sound cues, so the stereo track is silent.
The command stages the MP4, verifies its format and fully decodes it before
printing its absolute path. Existing outputs are preserved.

A film in an established look needs no scene module. Its manifest names the
[kit's standard scene](docs/harness-design.md#kit), its beats name
[components](docs/component-reference.md) and its
[brand kit](docs/harness-design.md#brand-kit) supplies the colours, fonts and
motion. Render the fixture with
`./render-film films/kit-fixture/headline.json preview renders/headline.mp4`
and run `./tests/kit-headline.sh` and `./tests/brand-kit.sh` for its checks.
`films/kit-fixture/cards-counter-end-card.json` shows a card row, a stat
counter and a logo end card under a progress marker, checked by
`./tests/kit-cards-counter-end-card.sh`.

Run `./tests/render-film.sh` for the end-card checks. Install `jq` for the
validation, film manifest, master profile and sound cue tests. The
[timeline validation guide](docs/timeline-validation.md),
[motion study](films/motion-study/README.md),
[master profile guide](docs/master-profile.md) and
[sound cue guide](docs/sound-cues.md) document the remaining checks.

Use the [look review kit](docs/look-review.md) to create frame-labelled contact
sheets and record an independent verdict. The initial three-second fixture
rendered and verified in 2.9 seconds on the production Mac. All 90 decoded
frame hashes matched on repeat, including a render with outbound network
connections denied. The supplied raster logo is used for this test. The
[trial review](films/esmer-market/reviews/one-beat-look-review.md) records
the two revisions and the remaining phone-size type concern. Render
[the glyph check](films/esmer-market/glyph-check.json) with the same command
to inspect Turkish İ, ş and ğ.

## Render *From Brief to Video*

Install the macOS Command Line Tools for Swift and make sure `ffmpeg` and
`ffprobe` are on your PATH. From the repository root, render to a fresh output
path in an existing directory.

```sh
./render examples/from-brief-to-video.json from-brief-to-video.mp4
open from-brief-to-video.mp4
```

The [first timeline](examples/from-brief-to-video.json) plays Write for 3 seconds,
Animate for 4 seconds and Export for 3 seconds. Watch for readable titles, smooth
transitions at 3 and 7 seconds, and enough time to take in the closing image.

Each beat has a title, a duration in seconds and a motion (`write`, `bounce` or
`play`). The renderer rounds each duration to the nearest frame at 30 fps. It
prints the MP4’s absolute path after verifying a silent 1280 × 720 video stream,
the duration and a full decode. It preserves any existing output file.

For a shorter preview, run `./render examples/one-beat.json write.mp4`.

Run the command-level tests with `./tests/render.sh`, `./tests/validation.sh`
and `./tests/first-cut.sh`.

## Blender study

The [gladiator duel study](concepts/duel/README.md) includes an offline Blender-to-MP4 fixture with editable timing and audio.
