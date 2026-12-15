# Director approval for the gladiator duel

On 12 December 2026, the creator approved **Direction A with the clash on frame 76** after reviewing the animatic. This records the visual direction and timing decision for [#29](https://github.com/AltanEsmer/Video-Gen/issues/29).

The approved camera starts near performer height, tracks laterally and lowers into the final two-shot. It stays continuous at real-time speed. The framing briefly widens from 41 mm to 34 mm during the strike to keep the raised blade visible, then returns to 41 mm.

| Beat | Frames | Approved cue |
| --- | --- | --- |
| Approach | 1–48 | — |
| Sword meets shield | 49–96 | Clash on frame 76, 3.125 s |
| Shield reversal | 97–144 | Reversal impact on frame 116, 4.792 s |
| Kneeling finish | 145–192 | Knee on frame 160, 6.625 s |

Frame 1 starts at zero. The animatic runs for 8.000 seconds at 24 fps.

## Approved local artifacts

The main project checkout holds the approval set in `renders/duel/animatic/recommended/`. Keep its editable project and guide WAV together so Blender can find the audio offline.

| Artifact | SHA-256 |
| --- | --- |
| `timeline.json` | `e4a2d11c603b07882b0ba5b757244b098cccdc7d5d98d2d79674cf5438f48817` |
| `animatic.mp4` | `930597e2057ad03df9f6a4f77974393788de1657af518fe88aaf291213772947` |
| `animatic.blend` | `94bcc53979363d7f5a94eb9a78421737331cac7ebbb79c64232a84efcbf0bf69` |
| `guide.wav` | `e6537369f3aa1d6b1bda64fa305dae22abe232c8bc5bba5993db11e81468bff5` |

The six style frames and both camera projects remain in `renders/duel/directions/`. The comparison cut remains in `renders/duel/animatic/clash-frame-81/`. The timing, streams and complete decode were checked for both review cuts. The decoded stereo mix passed cue verification at frames 76, 116 and 160 for the approved cut and frames 81, 116 and 160 for the comparison.

## Production notes

The approved preview is 768 × 432 with a 48 kHz stereo guide. Spatial stereo remains the proposed delivery format. The creator has made no separate decision about HRTF binaural processing. Carry forward the approved picture cues and arena perspective while refining picture-specific foley and checking the mix on headphones and speakers.

The preview uses stylized procedural characters, rigid costume pieces, static crowd stand-ins and simple sand particles. It establishes camera placement, visual continuity and action timing. Production still needs credible anatomy and weight, physical contacts, cloth and crowd motion, skin and metal detail, dust and lighting, and the independent Blender scene audit before the 4K master.
