# Working on the Video-Gen harness

Start with the [harness design](docs/harness-design.md) and [agreed scope](docs/scope.md). Use the [glossary](GLOSSARY.md) for project terms. The [decision records](README.md#accepted-decisions) explain the tradeoffs.

## Develop a film

- Record the audience, promise, duration, output requirements and [review mode](docs/adr/0004-choose-how-to-review-a-film.md). Use Director mode for the Esmer Market proving film, a 12–15 second vertical film with three beats.
- Follow the production stages from the brief through the reference board, style frames, look review, animatic, creator timing approval, cut, look review and file verification. In Director mode, get the creator's choice of direction after the style-frame review and before the animatic. Preserve approved work and decisions when changing modes.
- Use one issue per stage and keep review fixes in that stage's issue. Record the reviews and creator decisions alongside the brief. Escalate unresolved look failures after two send-backs.
- Use original, CC0 or CC BY assets from sources that require no account, trial or payment. Store the files locally and credit third-party assets per film. Blender may be used by hand for asset preparation and glTF export.

## Keep the render repeatable

- Use Astra 6.3 in Codex for authoring within the existing allowance. Keep paid APIs, hosted renderers, new subscriptions and trials out of the workflow.
- Put ordered beats, durations, cue times and motion choices in editable JSON. Keep distinctive shots in each film's scene modules. A timing edit should change only the timeline. Save every revision as a new timeline and render to a fresh output path.
- Draw new films with three.js and capture each frame in pinned headless Chromium against a fixed clock. Use local files and fonts. The command should run offline after setup, validate before drawing, encode with FFmpeg, verify before publication and print the absolute output path.
- Use the preview profile for iteration and the master profile for delivery. Both profiles share framing and timing. Open and inspect the first one-beat MP4 before producing the full film.

## Preserve the first fixture

Keep the original Swift and AppKit renderer and *From Brief to Video* reproducible through the original command. Run `./tests/render.sh`, `./tests/validation.sh` and `./tests/first-cut.sh`. The [fixture acceptance checks](docs/harness-design.md#first-acceptance-test) describe the two timeline versions.

## Handoff for all work

- Run focused tests during implementation and relevant tests and lint before handoff. Keep commits small and use imperative Conventional Commit messages. Report commit hashes, checks run, output paths, and unresolved limitations. Separate automated results from the remaining viewing and listening checks.

## Agent skills

### Issue tracker

Track issues and specs in GitHub Issues for AltanEsmer/Video-Gen. See `docs/agents/issue-tracker.md`.

### Triage labels

Use the five default triage labels. See `docs/agents/triage-labels.md`.

### Domain docs

Use the single-context layout with `GLOSSARY.md` and `docs/adr/`. See `docs/agents/domain.md`.
