# Gladiator duel

The Blender study renders a saved project and a data-only timeline through one local command. The first fixture exercises the pipeline with a moving cube and an audible timing marker.

```sh
mkdir -p renders
concepts/duel/render concepts/duel/timeline.json preview renders/duel-test.mp4
open renders/duel-test.mp4
```

The test scene was authored through the Blender MCP background tool and saved in Blender 5.3.1. It uses Blender's bundled starter geometry and Workbench rendering. The sine marker serves as a timing reference for this fixture. Check that the cube travels across the view and the marker sounds at 3 seconds. Natural recordings belong to the separate audio study.

The command requires the local macOS Swift toolchain, Blender, FFmpeg and ffprobe. Use `BLENDER_BIN` if Blender lives outside Applications. Rendering needs neither a network connection nor an MCP session.

The timeline locates the saved Blender project with `scene`. Use `audio` for a local guide mix and `assets` to list additional files the command must verify before Blender starts. Those paths are relative to the timeline. Beat durations must each occupy at least one frame at 24 fps and total 192 frames. The test fixture exercises those generic input rules and places a test tone at its first one-based `cue`.

A prepared gladiator cut uses the four ordered two-second beats. Its saved Blender clock, contact markers, relative WAV and cue sheet must agree with the timeline. The finished cut also checks each foot plant against the mapped performance frames. Edit a copy of the timeline and run `render-animatic --timeline EDITED.json FRESH_DIR` to rebuild motion and sound together. Retain `--production --finish` for a finished cut. The plain `render` command opens an existing project and checks its agreement with the timeline before drawing. It does not evaluate arbitrary scene scripts. The production master is verified with the cue sheet before the new MP4 is published.

Preview exports at 768 × 432. The master profile targets 3840 × 2160. Both profiles render all 192 frames and verify that the picture and 48 kHz stereo soundtrack each play eight seconds from time zero. The command fully decodes both tracks before printing the absolute output path. Use a fresh destination in an existing directory for each cut.

Run `tests/duel.sh` to verify a preview and rejection of invalid input.

## Feasibility sample

```sh
mkdir -p renders/duel
concepts/duel/render-feasibility renders/duel/feasibility
```

The benchmark rebuilds the scene from the original procedural arena and character artwork. It saves a reusable Blender scene, a native 4K image of frame 28, a silent 12-frame motion sample starting at frame 24, and a render log. Use a fresh output directory for each run. The same local Blender and FFmpeg tools work without a network or MCP session. The benchmark requires Cycles Metal and the first run can spend several minutes warming its render kernels.

## Director style frames

```sh
mkdir -p renders/duel
concepts/duel/render-directions renders/duel/directions
```

Open the comparison JPEG with Direction A on the left and Direction B on the right. From top to bottom the rows show the opening approach, the sword meeting the shield, and the final tableau. The command also saves six individual frames and two editable Blender projects from the same performance and lighting. Each still is 1152 × 648, rendered in Cycles Metal with six samples and denoising.

**Direction A** starts at performer height with a 41 mm lens and tracks laterally, settling lower at the finish. Its shallower depth of field isolates the bronze and iron costumes from the arena. Choose this framing to emphasize what each fighter does and where the viewer should look during the reversal.

**Direction B** uses a lower, wider position with a 31 mm lens. The frame gives more space to the crowd and upper arcades while keeping the two performers visible. The wider view favors arena scale and historical setting.

The recommended direction for the animatic is A. Its tighter framing keeps the opening stances, contact and final posture readable. B is available if establishing the Colosseum matters more. Both are layout studies. Their procedural character meshes, simplified crowd, rigid fabric, contact poses and lighting remain subject to the quality gaps in the feasibility review. The choice of direction and timing remains open for Director review.

## Eight-second animatic

```sh
mkdir -p renders/duel/animatic
concepts/duel/render-animatic renders/duel/animatic/recommended
concepts/duel/render-animatic renders/duel/animatic/clash-frame-81 --cue clash=81
```

The two cuts use Direction A, with a brief widening during the strike to keep the raised blade visible. Each cut folder contains the MP4, editable Blender project, relative `guide.wav` for the project, picture timeline, and guide timing. Keep the project and WAV together. Blender 5.3.1, the local Swift toolchain, Apple Metal, FFmpeg and Python 3 are sufficient to rebuild the previews with no network or MCP session.

The cue options are `clash`, `bash` and `knee`. You can also copy a cut’s `timeline.json`, edit one of its cue frames and pass `--timeline EDITED.json` with a fresh output directory. The four beats retain two seconds each. Picture motion and sound cues share the same 24 fps clock. The guide uses the recordings and credits in the arena audio study.

Both cuts decoded fully at 768 × 432, 192 frames and 24 fps, with 8.000 seconds of 48 kHz stereo. The second cut moves the first contact five frames later from frame 76 to 81. A clean Blender session reopened both projects and found identical performer transforms at the respective contacts, with unchanged poses at the checked beat boundaries and at the later two contacts. Correlating the direct sounds in the decoded mixes against the guide recordings found zero samples of shift from the intended f76 or f81, f116 and f160 cues at 12 kHz analysis resolution.

```sh
tests/duel-animatic.sh
python3 tests/duel-animatic-sync.py renders/duel/animatic/recommended 76
python3 tests/duel-animatic-sync.py renders/duel/animatic/clash-frame-81 81
```

Review the approach, readability of both contacts, backward recovery, and length of the final kneeling pose before approving the timing. The sand particles are a visual timing guide. Cloth, anatomy, collision response, crowd variation and lighting still use prototype treatments. The guide uses stereo panning and arena reflections. Final foley, headphone and speaker checks, the independent production scene audit and the native 4K master are later milestones.

The [Director approval record](director-approval.md) identifies the selected direction and exact timing artifacts.

The [production cast study](characters-review.md) records the local portrait and motion checks.

The [production picture finishing notes](finishing-review.md) document the finished preview, local rebuild and known visual limits.

Use the [4K master instructions](master-review.md) to render and verify the audited cut offline.
