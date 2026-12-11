# Working on the Video-Gen harness

Start with the [harness design](docs/harness-design.md) and [agreed scope](docs/scope.md). Use the [glossary](GLOSSARY.md) for project terms. The [decision records](README.md#accepted-decisions) explain the tradeoffs.

## Start a new brief

- Record the audience, promise, duration, output requirements and [review mode](docs/adr/0004-choose-how-to-review-a-film.md). Use Director mode for the [Video-Gen launch](concepts/launch/README.md). Present style frames and the animatic, then wait for the creator to choose the direction and approve timing before full production.
- In Autonomous mode, deliver a first cut directly. In Studio mode, pause for review at each scene. Preserve approved artifacts and decisions when changing modes.
- Use original artwork. Keep custom scene experiments separate from the shared renderer and keep timing editable. Verify each preview against its own brief and report unresolved visual or audio checks.

## Keep the render repeatable

- Use Astra 6.3 in Codex for authoring. Stay within the existing allowance. Keep paid APIs, hosted renderers, new subscriptions, and trials out of this workflow.
- Put each cut’s ordered beats, titles, durations, and motion choices in editable JSON. Keep drawing, supported motions, and encoding in the shared renderer. A timing edit should change only the timeline.
- Provide one local command that runs without Codex or a network connection. Validate before drawing, render with Swift on macOS, encode with FFmpeg, verify the MP4, then report its path. Document the actual command in the README when it works.
- Use AppKit for text on this Mac. The [local tool checks](docs/adr/0002-render-locally-on-macos.md#local-evidence) explain why relying on FFmpeg’s `drawtext` would fail here.

## Build and review the first example

1. Render one beat. Open the MP4 and inspect the text, shapes, and movement before building the full example.
2. Run *From Brief to Video* through the same command using the [fixture timings](docs/harness-design.md#first-acceptance-test). Exercise invalid input too. Missing titles, nonpositive durations, and unsupported motions should fail before rendering and identify the beat and problem.
3. Check the first MP4, show the creator where to open it, and pause for feedback. Explain what to watch for in plain language.
4. Save the [timing revision](docs/adr/0003-verify-a-timing-only-revision.md) to a new timeline and render to a different path. Keep both timelines and both MP4s available for comparison.
5. Try a second brief before expanding the timeline format. Let that brief guide new motions, assets, or audio support.

## Verify each cut of the first example

- Use ffprobe to confirm a 1280 × 720 video stream, 10 seconds of playback, and no audio stream. Decode the entire MP4 with FFmpeg to catch errors.
- Watch both cuts for readable titles and smooth transitions. Confirm Export begins one second earlier in the revision and holds until the same ending. Report any visual checks still pending separately from automated results.

## Handoff for all work

- Run focused tests during implementation and relevant tests and lint before handoff. Keep commits small and use imperative Conventional Commit messages. Report commit hashes, checks run, output paths, and unresolved limitations.

## Agent skills

### Issue tracker

Track issues and specs in GitHub Issues for AltanEsmer/Video-Gen. See `docs/agents/issue-tracker.md`.

### Triage labels

Use the five default triage labels. See `docs/agents/triage-labels.md`.

### Domain docs

Use the single-context layout with `GLOSSARY.md` and `docs/adr/`. See `docs/agents/domain.md`.
