# Use Astra 6.3 for authoring and render locally on macOS

**Status** — Accepted. [ADR 0005](0005-render-new-films-with-three-js.md) supersedes Swift drawing for new films. Local, offline rendering with one command, FFmpeg and zero added spend remains in force.

## Decision

Use Astra 6.3 in the existing Codex allowance to turn a brief into a [saved timeline](0001-save-timelines-separately-from-rendering.md). One local command should validate the timeline, draw frames in Swift, encode an MP4 with FFmpeg, check the result, and print the output path. A saved timeline must render without a model turn.

## Why

The creator wants to try small changes without paying for API calls, hosted rendering, subscriptions, or trials. Keeping the drawing and encoding on this Mac makes each timing edit cheap to test. The same renderer can later run timelines authored by Sol under the same conditions.

## Consequences

The original macOS fixture uses Swift and AppKit for system-font text and shapes. It remains reproducible with its original command.

## Local evidence

During planning, FFmpeg and ffprobe 8.1 were available on this Mac. Temporary offline tests confirmed silent MP4 encoding and H.264 video with `yuv420p`. This FFmpeg build lacked `drawtext`. Swift and AppKit drew system-font text into a PNG that FFmpeg successfully encoded into an MP4.

These checks establish tool compatibility on this machine. Full-size animation, timing, and readability still need the [first render and review](../harness-design.md#first-acceptance-test).
