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

At the four beat boundaries and the adjacent cue frames, both performers
and props remained inside the camera frustum. The sampled planted soles were
within 3 mm of the sand. Evaluated mesh overlap checks around the strike and
reversal found contact at the two cue frames and no cross-performer overlap
in the checked frames on either side. At the strike the blade touches the
shield boss. The reversal includes a small mask-to-shield intersection and
should receive a dedicated close geometry check before the master.

The preview uses physically based shaders and procedurally modeled performers.
It is a production motion review, with the final cloth and dust refinements,
audio mix, independent scene audit and native-resolution appearance still
subject to review.
