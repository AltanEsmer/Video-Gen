# Production picture finishing

Run the preview and native inspection frames from the repository root.

```sh
mkdir -p renders/duel
concepts/duel/render-animatic renders/duel/finish --production --finish
```

The command creates a fresh cut folder with `performance.blend`, `performance.mp4`, `timeline.json`, `guide.wav`, the audio cue sheet and native frames 76 and 166. The saved scene targets 3840 × 2160 at 24 fps and 192 frames. The review MP4 uses 768 × 432 and three samples. The native inspection frames and saved scene use five Cycles samples for this pass.

The default finish command builds the 48 kHz stereo mix from the final cue sheet. Use `--mix PATH --mix-cues PATH` to carry a prepared WAV and its matching cue sheet into a fresh cut folder. The supplied mix and picture timeline must describe the same contacts. Keep the saved scene and its relative WAV together when reopening the project.

## Picture and motion

- Keep the approved track and the approved sword, reversal and knee cues on frames 76, 116 and 160.
- Use centered .45-frame motion blur, f/1.05 depth of field, denoising and a fixed sampling seed. Apply AgX with the Medium High Contrast look, +0.20 exposure and a modest reduction in saturation.
- Add leather ankle wraps that bridge from each sandal into the lower leg. Resolve the visible gap without shifting the approved foot controls.
- Add local volumetric haze behind the fighters and timed dust at the visible footfalls and knee landing. Anchor dust to the evaluated pose on each contact frame and fade its density as the wisps expand.
- Adjust the skirt panels with damped, editable fold responses after the three contacts. The panels, ankle geometry and dust preserve the original frame clock.

## Reopening and rebuilding

The saved project contains all materials, cloth keys, atmosphere, and dust keys. There are no simulation caches to move or bake. Blender regenerates the same stage from the local sources and timeline. The stage opens offline. No external texture, character, or crowd downloads are required for the render.

```sh
tests/duel-finish.sh
/Applications/Blender.app/Contents/MacOS/Blender --background renders/duel/finish/performance.blend \
  --disable-autoexec --python-exit-code 1 --python tests/duel-finish-scene.py
```

The finish remains visibly stylized. Body shape, face performance and some costume edges are simplified. Cloth response uses keyframes. Its behavior does not represent a full cloth collision simulation. Natural contact force, photoreal skin and long-run temporal consistency still require the independent scene audit and playback review.

## Verification and timings

The approved final WAV and source cue sheet match the copies in the cut folder byte for byte. The preview fully decodes to 192 picture frames with exact 1/24-second timestamps and 8.000 seconds of 48 kHz stereo. The decoded physical cue test found no residual offset for the three main contacts and 13 recorded footsteps. FFmpeg flagged no scene changes at the tested threshold. Ordered frame sheets cover all 192 frames, with closer inspections at both impacts and the kneeling finish. Frame sheets show the gross motion and continuity. Fine temporal shading and playback quality remain part of the final review.

The preview built and encoded in about 450 seconds on the local Apple M4 Pro. The native check saved frame 76 after 22.958 seconds and frame 166 after 46.278 seconds total. At this throughput, 192 frames would take about 74 minutes at the five-sample setting. This is a two-frame projection. Scene complexity, GPU load and warmup can change the master time.

Both native checks decoded at 3840 × 2160. The frames retain warmed metal reflections, contact shadows, depth separation and some light knee dust. The ankle wraps cover the earlier shin-to-sandal gap. Native inspection of frame 166 still shows a small separation between the Bronze foot and part of the sandal sole. The eye guards, armor shaping and surface detail remain recognizably procedural at native size. These checks do not certify photorealism.
