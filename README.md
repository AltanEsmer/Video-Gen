# Video-Gen

Video-Gen is a planned macOS harness for turning a written brief into a motion-graphics video. Astra 6.3 writes an editable JSON timeline in Codex. The goal is to render that timeline locally with one command, then revise a cut without rebuilding the animation.

**Status** — The design is agreed. The renderer, example timelines, and first cut are still pending. The first example will be *From Brief to Video*, a silent 10-second MP4. A Sol comparison can follow once the Astra workflow works.

## Start here

- Read the [scope](docs/scope.md) for the agreed constraints and the [harness design](docs/harness-design.md) for the build order and acceptance checks.
- See the [glossary](GLOSSARY.md) for project terms and [AGENTS.md](AGENTS.md) for instructions when working on the harness.

## Accepted decisions

1. [Save editable timelines separately from rendering](docs/adr/0001-save-timelines-separately-from-rendering.md)
2. [Use Astra 6.3 for authoring and render locally on macOS](docs/adr/0002-render-locally-on-macos.md)
3. [Prove revisions with one timing change](docs/adr/0003-verify-a-timing-only-revision.md)
