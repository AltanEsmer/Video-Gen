# End-card look review trial

- Film and stage — Esmer Market one-beat harness trial
- Rendered revision — the 3-second preview from `end-card.json` at `ba0284a`, with the supplied raster logo
- Reviewer — fresh high-effort session given the [film brief](../brief.md), [reference board](../references.md), and rendered still and contact sheets
- Frame convention — zero-based decoded frame numbers at 30 fps
- Send-backs used before review — 0 of 2

| Criterion | Verdict | Evidence and requested improvement |
| --- | --- | --- |
| Composition and hierarchy | Pass | In `end-card-verified.png`, 01:00 reads first. The logo and landmark line are easy to find. |
| Colour and light | Fail | In `end-card-verified.png` and overview frame 24, the paper footer is the dominant bright area. The diffuse green halo gives the sign little sense of lighting its surroundings. Add a tight warm spill immediately below the sign, taper it into the pine background, and reduce the paper area while retaining clear space around the logo. |
| Type | Pass | The verified still shows legible hours and landmark copy, including the Turkish characters used on the card. |
| Motion | Pass | Motion frames 0–15 show the sign settling into a level position. Overview frames 16–89 show stable framing at the sampled points. |
| Continuity between beats | Pass for internal consistency | The sign, logo and landmark remain consistent through the settle and hold. Between-beat transitions are untested. |

**Evidence limits.** The stills and contact sheets leave playback cadence, reading time on a phone, audio, source-logo fidelity, the full camera path and grocery silhouettes unverified.

**Gate decision.** Fail. First send-back for colour and light. The next review should check the sign spill and paper footer. Escalate any failures that remain after two send-backs.

## Reproduce the review inputs

Run from the repository root with the dependencies installed. These commands use the original one-beat timeline and the current renderer. Preserve the original render from `ba0284a` when comparing lighting revisions.

```sh
mkdir -p renders/esmer/look-trial
./render-film films/esmer-market/end-card.json preview renders/esmer/look-trial/end-card-verified.mp4
./render-film films/esmer-market/end-card.json preview renders/esmer/look-trial/end-card-verified.png --still 1.125
./contact-sheet renders/esmer/look-trial/end-card-verified.mp4 renders/esmer/look-trial/one-beat-overview.png
./contact-sheet renders/esmer/look-trial/end-card-verified.mp4 renders/esmer/look-trial/one-beat-motion.png --cue 12 --step 3
```

## First revision at b0c77fb

A fresh high-effort reviewer saw only the brief, board, still at 1.125 seconds, overview and motion sheet. One of two send-backs had been used.

| Criterion | Verdict | Evidence |
| --- | --- | --- |
| Composition and hierarchy | Pass | The time leads the reading order. Logo and landmark follow. |
| Colour and light | Pass | The warm spill anchors the sign. Paper behind the logo keeps the two colours distinct. |
| Type | Fail | The still and overview frames 0–89 add “İyi akşamlar, Yeni Boğaziçi” as an extra reading stop. Remove the greeting and accent dot. |
| Motion | Pass | The sign settles early and stays steady at the samples from frames 16–89. |
| Continuity between beats | Pass within this beat | Internal framing holds. Transitions remain untested. |

**Decision** — Second send-back. Use the brief's three lines and retain the extra Turkish glyphs in a separate test.

## Second revision at c815ef6

A new high-effort reviewer received the same brief and board with the revised still and both sheets. Both send-backs had been used.

| Criterion | Verdict | Evidence |
| --- | --- | --- |
| Composition and hierarchy | Pass | Closing time reads first, with logo and location below. |
| Colour and light | Pass | The warm spill and smaller paper panel preserve contrast. |
| Type | Fail | In the still and overview frame 24, “’e kadar açık” is about a quarter of the digits' height and hard to read at feed scale. Enlarge it while keeping 01:00 dominant and the Turkish phrase together. |
| Motion | Pass | The sign levels across motion frames 0–18. The overview samples hold through frame 89. |
| Continuity between beats | Pass within this beat | The sign, logo and location persist. Other beats remain untested. |

**Decision** — The trial failed the type check. The creator was shown the outstanding issue on 15 December 2026 after two send-backs. Carry the phone-size reading check into the style directions. These records exercise the kit on a test card and give no direction, timing or production approval.

To reproduce each trial, use its listed commit with the render commands above and fresh paths. For the first trial, use the contact-sheet command from the kit commit `6ea26b0` on the previously rendered MP4. The later trials include the kit. The same playback and listening limitations apply throughout.
