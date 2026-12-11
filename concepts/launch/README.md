# Video-Gen launch study

**Director mode · 30 seconds · 16:9 · Signal → Afterglow · stereo score · revised landscape awaiting review**

Introduce Video-Gen to creators who want to direct a film in words and control the timing themselves. Show one sentence becoming a landscape, then show what happens when the creator asks for a longer hold. The timing graphic is a diagram of an edit. Video-Gen currently uses JSON and a local command.

The reference is the continuity of the underwater sequence in [OpenAI’s launch film](https://www.youtube.com/watch?v=DqJv5m-Tr6s&t=70s). Keep a single subject recognizable as its form changes. Our subject is the line of light across the water. Use original artwork throughout.

## Creative direction

The creator approved Signal flowing into Afterglow, more realistic 3D terrain and instrumental music with synchronized effects. The initial layered shapes were difficult to recognize as mountains. The replacement uses one terrain model for both looks. The camera moves through a valley as the sun clears the snowy ridges, and the rippled lake reflects those same peaks.

The frames below show the selected finish, the alternative Ink treatment and the opening Signal treatment.

![Afterglow, Ink and Signal from left to right](treatments.jpg)

| Direction | Visual idea | Tradeoff |
| --- | --- | --- |
| Afterglow | Snow catches the first light above a mountain lake. | The shift from a drawn line to a physical landscape is the main reveal. |
| Ink | A pale paper sky, charcoal ridges and a red disc. | Graphic and quiet, with less emphasis on natural light. |
| Signal | A luminous horizon and fine cyan contours on midnight blue. | Makes the underlying geometry visible and keeps the finish technical. |

## Storyboard

| Seconds | What the viewer sees | Why |
| --- | --- | --- |
| 0–5 | “Turn a line into a sunrise.” A thin line grows beneath the brief. | Establish a concrete request. |
| 5–10 | The line spreads across the screen. Contours rise from it. | Connect the words to the landscape. |
| 10–17 | Light spills over the ridges and catches on the water. | Give the image time to develop. |
| 17–22 | Pull back to reveal the timing diagram. The sunrise gains time. | Show the creator directing a revision. |
| 22–26 | Return to the image and let the light linger. | Let the viewer feel the edit. |
| 26–30 | The horizon settles into the Video-Gen signature. | Connect the result to the product. |

The diagram illustrates shortening the next beat to extend the sunrise at a fixed total runtime. It does not change the first example or resolve its pending revision. The original instrumental track uses synthesized chords, bell tones, air and key taps. Cues follow the beat durations, including two clicks at the start and end of the timing change. There is no narration.

## Review

Review the mountain silhouette and reflection at 10–17 seconds, then the timing change at 17–22 seconds. The terrain is procedural and the sound is synthesized. The study uses Swift, AppKit and Metal. It does not add motions to the production command or select a new technology stack.

## Render the study

On a Metal-capable Mac with Swift, FFmpeg and ffprobe installed, run the following from the repository root.

```sh
LAUNCH_HD=1 ./concepts/launch/preview
```

The command creates a new local directory under `renders/launch-afterglow` and prints its path. Open `animatic.mp4` for the 1080p review cut or compare the three 1920 × 1080 PNGs. Omit `LAUNCH_HD=1` for a 720p preview. Pass `ink` or `signal` to preview a different finish. The contour sketch is common to all versions.

Edit [the storyboard](storyboard.json) to change copy or beat durations. This prototype rounds each beat to the nearest frame at 24 fps. Run `./tests/launch.sh` to check the 30-second 720p preview, its stereo audio levels and three style frames. The original `./render` command still uses the first example’s timeline format.
