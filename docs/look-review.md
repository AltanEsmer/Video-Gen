# Look review kit

Use the kit at the style-frame and cut gates. Set up the harness dependencies once as documented in the README. To make sheets from a local cut, run these commands from the repository root with fresh output paths.

```sh
./contact-sheet renders/cut.mp4 renders/overview.png
./contact-sheet renders/cut.mp4 renders/motion.png --cue 90 --step 3
```

The first command samples up to twelve frames evenly from the start to the end of the cut. The motion sheet shows up to nine frames around the exact cue, shifting the window when the cue is near a boundary. Frame numbers are zero-based in decoded order. At 30 fps, frame 90 occurs at 3 seconds, and a step of three frames spans a tenth of a second. Choose cues at motion starts, overlaps, landings or transitions. For style frames that have no cut yet, supply the rendered stills with stable identifiers. A sheet follows the shape of its cut: each frame is scaled to fit a 456 × 456 box, so a 4:5, square or landscape cut gives thumbnails of its own shape.

## Guided stills

A guided still shows what a platform's controls would cover. Render one for each beat that carries type or a logo, at a time when the beat has settled. Add `--guides` to a still command and name the file so that it cannot be taken for a frame of the film.

```sh
./render-film films/kit-fixture/safe-area.json preview renders/beat-1-guides.png --beat 1 --still 1.5 --guides
```

The magenta line runs round the format's [safe area](harness-design.md#safe-area), just outside it. The magenta tint lies over the part of the frame that controls can cover. The picture inside the line is exactly the film's. Guides are drawn on stills only, and the command refuses `--guides` for an MP4, so no cut can carry them.

A guided still shows where controls may reach. It is not a screenshot of the platform. The insets it draws are the film's own if its manifest sets them and the format's otherwise.

## Reviewer brief

Run the look review in a fresh, high-effort Astra session. Use only the film brief, its reference board and the rendered output provided for review. The rendered inputs can include stills, guided stills and both kinds of contact sheet. Use their labels to cite evidence. Work independently of the maker's rationale, timeline and source code.

Return **Pass** or **Fail** on all five criteria. For every failure, cite a frame number, time or still identifier and describe the visible issue and the improvement it needs.

| Criterion | What to judge |
| --- | --- |
| Composition and hierarchy | Is the intended focal point clear at phone size? Does the eye reach the message in the right order? On a guided still, do all type and logos sit inside the line? |
| Colour and light | Do the palette and contrast support the mood and readability in the brief? Does light belong to the scene? |
| Type | Is the copy readable and correct at the intended size? Check character shapes, spacing and the reading hold. |
| Motion | Do spacing and silhouettes show a deliberate ease, follow-through or hold? Use the motion sheet to check adjacent poses. |
| Continuity between beats | Do palette, camera direction, framing and recurring objects carry the audience across the cuts? |

State the limits of the review. A one-beat kit trial can establish internal consistency and must disclose that it supplies no evidence about transitions between beats. Treat a missing required shot or transition in a production review as a failure and cite the closest available frame or still.

## Record the result

Copy the [review record template](look-review-record.md) into the film folder and fill it in. Start at zero send-backs. A failed gate returns the work to the maker and consumes a send-back. Re-review the revised output in a fresh session. If any failures remain after two send-backs, bring the open failures and their frame citations to the creator. A passed review advances to the next gate.
