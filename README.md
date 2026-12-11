# Video-Gen

Video-Gen is a macOS harness for turning a written brief into a motion-graphics video. Astra 6.3 writes an editable JSON timeline in Codex. The goal is to render that timeline locally with one command, then revise a cut without rebuilding the animation.

**Status** — The one-beat renderer is available. The first complete example will be *From Brief to Video*, a silent 10-second MP4. A Sol comparison can follow once the Astra workflow works.

## Start here

- Read the [scope](docs/scope.md) for the agreed constraints and the [harness design](docs/harness-design.md) for the build order and acceptance checks.
- See the [glossary](GLOSSARY.md) for project terms and [AGENTS.md](AGENTS.md) for instructions when working on the harness.

## Accepted decisions

1. [Save editable timelines separately from rendering](docs/adr/0001-save-timelines-separately-from-rendering.md)
2. [Use Astra 6.3 for authoring and render locally on macOS](docs/adr/0002-render-locally-on-macos.md)
3. [Prove revisions with one timing change](docs/adr/0003-verify-a-timing-only-revision.md)

## Render one beat

Install the macOS Command Line Tools for Swift and make sure `ffmpeg` and
`ffprobe` are on your PATH. From the repository root, render to a fresh output
path in an existing directory.

```sh
./render examples/one-beat.json ./write.mp4
open ./write.mp4
```

The example timeline is editable JSON. Its beat names a title, duration in
seconds, and the renderer's `write` motion. The renderer works offline and
rounds playback to 30 fps. It prints an absolute path after verifying a silent
1280 × 720 video stream, the duration, and a full decode. It preserves any
existing output file.

Run the command-level tests with `./tests/render.sh`.
