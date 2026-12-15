# Production Colosseum stage

The production stage uses the Director-approved performer-height camera, arena
scale and 24 fps scene clock. The preview places the approved animatic stand-ins
on the production stage to show background, camera and performers together.

The travertine stands, raked sand, clothes, spectators, awnings, stairs and stone
ornament are original procedural geometry and materials. The stand has varied
skin tones, tunics, hair, seated and standing silhouettes, asymmetric poses and
a stronger wave of movement around the final crowd cue. Spectator material
batches share two displacement curves and individual seeded phase offsets.
Banners have independently phased cloth ripples. Blender generates all
geometry, variation and movement from local source without caches or links to
external assets.

The sun is fixed. Cycles traces soft moving contact shadows and reflections.
Distance-dependent shading gives the upper stands a warmer aerial perspective
without a global volume. The production integration owns any volumetric dust
around contact points.

## Rebuild and review

The scene was tested with Blender 5.3.1 and Apple M4 Pro Metal. From the
repository root, use a fresh output directory and set the local Blender app
path as needed.

```sh
mkdir -p renders/duel/colosseum-review
/Applications/Blender.app/Contents/MacOS/Blender --background --factory-startup \
  --python-exit-code 1 --python concepts/duel/preview_colosseum.py \
  -- renders/duel/colosseum-review full
ffmpeg -v error -n -framerate 24 -i renders/duel/colosseum-review/frame-%04d.png \
  -c:v libx264 -pix_fmt yuv420p -movflags +faststart \
  renders/duel/colosseum-review/colosseum-track.mp4
```

The full profile saves the editable Blender file, the native 3840 × 2160 frame
76 and all 192 preview frames at 480 × 270. Review the MP4 at normal speed to
see crowd movement, spacing and visual continuity. Inspect the still for stone,
sand, cloth and shadow quality. Run `./tests/duel-colosseum.sh` for a quick
end-to-end stage smoke check.

Run Metal renders serially on this Mac. Concurrent character and arena previews
exhausted GPU memory. The native sample completed before the animation run
failed and the animation was resumed from the editable scene.
