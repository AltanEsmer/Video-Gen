# Video-Gen

Video-Gen turns a brief into motion graphics and stylized 3D films on macOS. Astra 6.3 authors editable timelines in Codex. The harness combines local three.js rendering with creative stages and independent look reviews. Esmer Market is the proving film for the new workflow.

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
