# Gladiator duel

The Blender study renders a saved project and a data-only timeline through one local command. The first fixture exercises the pipeline with a moving cube and an audible timing marker.

```sh
mkdir -p renders
concepts/duel/render concepts/duel/timeline.json preview renders/duel-test.mp4
open renders/duel-test.mp4
```

The test scene was authored through the Blender MCP background tool and saved in Blender 5.3.1. It uses Blender's bundled starter geometry and Workbench rendering. The sine marker serves as a timing reference for this fixture. Check that the cube travels across the view and the marker sounds at 3 seconds. Natural recordings belong to the separate audio study.

The command requires the local macOS Swift toolchain, Blender, FFmpeg and ffprobe. Use `BLENDER_BIN` if Blender lives outside Applications. Rendering needs neither a network connection nor an MCP session.

The timeline locates the saved Blender project with `scene`. Use `audio` for a local guide mix and `assets` to list additional files the command must verify before Blender starts. Those paths are relative to the timeline. Use `cue` for the one-based contact frame within the beat. Beat durations must align to the 24 fps frame clock. The study can supply a trusted `prepare_scene.py` next to the renderer to apply timing to the scene before render. It reads the timeline path from `DUEL_TIMELINE`.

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
