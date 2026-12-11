# Video-Gen harness design

## Working on a longer film

Start with the audience, promise, duration and [review mode](adr/0004-choose-how-to-review-a-film.md). Map each scene to the question it answers for the viewer. Identify what carries through each cut, such as a line, an object or a camera move. In Director mode, bring the creator style frames and an animatic before investing in final shots.

Use the [launch study](../concepts/launch/README.md) to evaluate the next steps. Test a scene in isolation, check its entry and exit against its neighbors, then review the whole cut. For longer projects, measure the cost of rerendering a change before adding caching. Check whether a change to one scene can preserve the timing and appearance of unrelated scenes.

The shared renderer supports three motions and a silent 720p output. The launch study separately renders a 3D landscape on the GPU and times a synthesized score to the storyboard. Scene-level rendering, general audio mixing and caching remain future work. Keep the existing command and first fixture reproducible while exploring them.

## What the harness does

The harness gives Astra 6.3 a repeatable way to turn a brief into a cut you can watch and revise. It connects a written brief, a saved timeline, one local render command, and a review step.

1. The creator describes the video in a brief. Astra turns it into a timeline in Codex.
2. The render command validates the timeline, draws frames with Swift on macOS, and encodes the MP4 with FFmpeg. Rendering a saved timeline works independently of Codex.
3. The same command checks the output and reports the file path so the creator can review it.
4. The creator requests a specific revision. Astra saves a new timeline and renders it to a new MP4 so both cuts can be compared.

## What goes in the timeline

Start with only the information the test video needs. Each beat has a title, duration, and a supported motion. The renderer owns the shared drawing and encoding rules. Astra can adjust the timing or content by editing the timeline. A new motion becomes useful after it works in the renderer and can be requested in a timeline.

This boundary lets the project reuse the renderer across videos and later compare model-authored timelines under the same conditions. See the [timeline decision](adr/0001-save-timelines-separately-from-rendering.md).

## First acceptance test

Use *From Brief to Video* for both cuts.

| Beat | First cut | Revised cut |
| --- | ---: | ---: |
| Write | 3 seconds | 3 seconds |
| Animate | 4 seconds | 3 seconds |
| Export | 3 seconds | 4 seconds |
| Total | 10 seconds | 10 seconds |

- **Before rendering** — Verify that every beat has a title, a positive duration, and a supported motion. Reject invalid timelines with an error that identifies the beat and the issue.
- **After rendering** — Use ffprobe to verify a 1280 × 720 video stream, a 10-second duration, and the absence of an audio stream. Check that the MP4 decodes successfully.
- **During review** — Watch both cuts. Check that the titles are readable, the transitions work, and Export starts one second earlier in the revision while the video ends at the same time. Keep both timelines and both MP4s for this comparison.

## Build order

1. Render one beat locally and open the MP4 to verify the text, shapes, and movement.
2. Run the full three-beat fixture through the timeline and render command. Verify the output and exercise one invalid timeline.
3. Perform the timing revision by changing the timeline and using the same command. Watch the two cuts side by side.
4. Run a second brief before expanding the timeline. Extend the renderer where that real brief needs more, such as a screenshot or a new motion.
