# Render new films with three.js

**Status** — Accepted

## Decision

Use three.js as the drawing backend for new films. A pinned headless Chromium loads local files and captures frames on a fixed clock. FFmpeg encodes the result. One command validates the timeline and assets, verifies the staged MP4, publishes it to a fresh path and prints the absolute path. After setup the saved timeline renders offline with no model turn.

This supersedes drawing in Swift from [ADR 0002](0002-render-locally-on-macos.md). Its local rendering, one command, FFmpeg and zero-spend constraints still apply. *From Brief to Video* remains the frozen Swift fixture. Blender is available for manual asset preparation, including glTF export.

## Why

Previous Director studies used different renderers and shared little beyond their output checks. A common capture path and motion vocabulary let the next film reuse what the last one learned. Motion graphics and stylized 3D fit the local rendering budget.

## Consequences

The film folder owns its scene modules. The shared harness owns timing, motion functions, capture, encoding and verification. The preview and master use the same timing and composition, with a higher resolution and more finishing effects in the master. The Esmer Market film is the first test of the new workflow.
