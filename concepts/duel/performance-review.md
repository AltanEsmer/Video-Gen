# Production performance preview

Use the approved Direction A timeline to build and render the editable
production performance. Choose a fresh destination below an existing directory.

```sh
concepts/duel/render-animatic --production \
  --timeline renders/duel/animatic/recommended/timeline.json \
  renders/duel/performance
```

The command creates the timeline, editable Blender project, cue sheet, guide
WAV and synchronized MP4 together. The Blender sound strip resolves
`guide.wav` relative to the project. Open the MP4 at normal speed to review
the approach, first contact, reversal and kneeling finish in sequence. The
existing `render` command can reproduce the already-built project.

The performance uses the production cast and Colosseum with the approved
tracking and lens animation, cue frames 76, 116 and 160, and the same guide
recordings as the animatic. A joint pass refines foot planting, torso balance,
gaze, bracing, recovery and reach. The pass runs before stage construction
to avoid evaluating crowd and banners during each joint edit.

Run `./tests/duel-performance.sh renders/duel/performance` to check a saved
preview’s dimensions, cadence, tracks, full decode and guide impact cues.
Without an argument, the test builds and renders a fresh preview.

## Motion review

Around the beat boundaries and contact cues, both performers and props
remained inside the camera frustum. The sampled planted soles were within
3 mm of the sand. The original preview at `renders/duel/performance/`
verified 768 × 432, 192 frames, 24 fps and 8.000 seconds, plus 48 kHz stereo
sound fully decoded with zero measured cue offset at 12 kHz. A six-frame
visual review covered the opening, approach, strike, reversal, and ending.

Evaluated mesh checks on the original project found an overlap of the blade
and shield boss at frame 76 and of the mask and shield at frame 116. A 3 mm
local withdrawal at each cue cleared both overlaps. The revised saved scene
had no detected cross-performer mesh overlaps at frames 73–79 and 112–120.

The revision also lowers the Bronze pelvis through the kneeling hold.
The right leg's evaluated surface reaches −2.6 mm at frame 160, −2.5 mm
at frame 170 and −2.4 mm at frame 192 against sand at −2 mm. The prior
preview MP4 remains available for comparison. Finishing will render the
revised poses with the approved cue timing.

The preview uses physically based shaders and procedurally modeled performers.
It is a production motion review, with the final cloth and dust refinements,
audio mix, independent scene audit and native-resolution appearance still
subject to review.
