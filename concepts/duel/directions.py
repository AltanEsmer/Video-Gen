"""Save and render both camera studies with an identical cast and arena."""

from pathlib import Path
import sys

import bpy

sys.path.insert(0, str(Path(__file__).resolve().parent))
sys.dont_write_bytecode = True

import actors
import arena
from feasibility import configure_metal, still
from tracking import track


def run(output):
    for obj in tuple(bpy.data.objects):
        bpy.data.objects.remove(obj, do_unlink=True)

    arena.arena()
    arena.daylight()
    actors.cast()

    scene = bpy.context.scene
    configure_metal(scene)
    scene.frame_start = 1
    scene.frame_end = 192
    scene.render.fps = 24
    scene.render.fps_base = 1
    scene.render.resolution_x = 1152
    scene.render.resolution_y = 648
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.render.use_persistent_data = True
    scene.cycles.samples = 6

    for direction, wide in (("A", False), ("B", True)):
        track(wide=wide)
        scene.frame_set(1)
        bpy.ops.wm.save_as_mainfile(filepath=str(output / f"direction-{direction}.blend"), compress=True)
        for frame in (1, 76, 188):
            still(scene, frame, output / f"{direction}-{frame:04d}.png")


if __name__ == "__main__":
    run(Path(sys.argv[sys.argv.index("--") + 1]))
