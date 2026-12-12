"""Rebuild the editable picture against the reviewed animatic timeline."""

from pathlib import Path
import sys
import json

import bpy

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))

import actors
from animatic_clock import cues_from
import arena
import sand
from tracking import track


def run(timeline, *, production=False, finish=False):
    for obj in tuple(bpy.data.objects):
        bpy.data.objects.remove(obj, do_unlink=True)

    cues = cues_from(timeline)
    if production:
        import colosseum
        import performance
        import performers

        actors.cast(make_gear=performers.gear, **cues)
        performance.refine(cues)
        colosseum.build()
    else:
        arena.arena()
        arena.daylight()
        actors.cast(**cues)
    track(wide=False)
    if not finish:
        sand.grains(cues["knee"])

    scene = bpy.context.scene
    # Keep the raised prop inside the frame during the contact beat.
    lens = scene.camera.data
    lens_peak = max(30, 34 - max(0, cues["clash"] - 76) * 0.4)
    lens_frame = max(50, min(90, cues["clash"] - 6))
    restore_frame = max(87, lens_frame + 3)
    for frame, length in ((46, 41), (49, 41), (lens_frame, lens_peak), (restore_frame, 41), (97, 41)):
        lens.lens = length
        lens.keyframe_insert("lens", frame=frame)
    scene.cycles.samples = 3 if production else 4
    scene.cycles.device = "GPU"
    scene.render.use_persistent_data = True
    scene.render.resolution_x = 768
    scene.render.resolution_y = 432
    scene.render.fps = 24
    scene.frame_start = 1
    scene.frame_end = 192
    if finish:
        from finish import apply

        apply(scene, cues)
    for name, frame in cues.items():
        scene.timeline_markers.new(name, frame=frame)

    # Keep the stereo guide beside the scene. The local harness mixes the same
    # WAV into the MP4 so scrubbing Blender and viewing the export share a clock.
    scene.sequence_editor_create().strips.new_sound(
        name="Arena guide", filepath=str(timeline.with_name("guide.wav")), channel=1, frame_start=1
    ).sound.filepath = "//guide.wav"
    scene.render.use_sequencer = False
    scene.frame_set(1)
    scene_name = json.loads(timeline.read_text())["scene"]
    bpy.ops.wm.save_as_mainfile(filepath=str(timeline.with_name(scene_name)), compress=True)


if __name__ == "__main__":
    timeline, *options = sys.argv[sys.argv.index("--") + 1:]
    run(Path(timeline), production="--production" in options, finish="--finish" in options)
