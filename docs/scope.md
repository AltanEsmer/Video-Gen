# Video-Gen harness scope

## Confirmed

- Use Astra 6.3 within the existing Codex allowance and render locally. The project has no added spend on paid APIs, subscriptions, hosted rendering, or free trials.
- Start with a small motion-graphics video. Use animated text, shapes, and diagrams, with the option to add user-provided screenshots or images as the workflow grows.
- Prove that one brief can become a finished MP4, then make one targeted revision through the same workflow. Use this baseline for any later Astra and Sol comparison.
- Give Astra the brief in Codex and have it save the instructions needed to render. Rerender those instructions with a single local command that needs no model turn.
- Save the instructions as an editable JSON timeline. Use a shared Swift renderer on macOS and FFmpeg for MP4 encoding.
- Use *From Brief to Video* as the first test. The cut is a silent, 10-second, 720p landscape video made entirely from text and shapes. Its three beats are Write, Animate, and Export.
- Render the first cut directly and pause for the creator’s feedback. Keep the first cut and the revised cut for comparison. Add audio and real assets after the first revision works.
- Move one second from Animate to Export in the revision. Both cuts must be playable, silent, 10-second MP4s at 1280 × 720, with readable titles and a visibly longer closing hold in the revised cut.

See the [harness design](harness-design.md) for the workflow, acceptance checks, and build order.
