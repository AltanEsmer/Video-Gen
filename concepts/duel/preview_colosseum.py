"""Render the production arena with stand-ins along the approved track."""

from pathlib import Path
import sys

import bpy

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))

from actors import cast
from colosseum import build
from cycles_device import configure_metal
from tracking import track


def run(output, profile):
    for obj in tuple(bpy.data.objects):
        bpy.data.objects.remove(obj, do_unlink=True)
    build()
    cast(clash=76, bash=116, knee=160)
    track(wide=False)
    scene = bpy.context.scene
    lens = scene.camera.data
    for frame, length in ((46, 41), (49, 41), (70, 34), (87, 41), (97, 41)):
        lens.lens = length
        lens.keyframe_insert("lens", frame=frame)
    scene.render.fps = 24
    scene.frame_start = 1
    scene.frame_end = 192
    scene.render.use_persistent_data = True
    scene.render.image_settings.file_format = "PNG"
    scene.frame_set(76)
    scene.render.resolution_x, scene.render.resolution_y = 3840, 2160
    scene.cycles.samples = 12
    configure_metal(scene)
    bpy.ops.wm.save_as_mainfile(filepath=str(output / "colosseum.blend"), compress=True)
    if profile == "full":
        scene.render.filepath = str(output / "native-0076.png")
        bpy.ops.render.render(write_still=True)
        scene.render.resolution_x, scene.render.resolution_y = 480, 270
        scene.cycles.samples = 2
        scene.render.filepath = str(output / "frame-")
        bpy.ops.render.render(animation=True)
    elif profile == "smoke":
        scene.render.resolution_x, scene.render.resolution_y = 480, 270
        scene.cycles.samples = 2
        scene.render.filepath = str(output / "arena-0076.png")
        bpy.ops.render.render(write_still=True)


if __name__ == "__main__":
    arguments = sys.argv[sys.argv.index("--") + 1:]
    run(Path(arguments[0]).resolve(), arguments[1])
