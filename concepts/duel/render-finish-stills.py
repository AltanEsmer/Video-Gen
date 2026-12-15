"""Render native inspection frames from the saved final scene."""

from pathlib import Path
import sys

import bpy

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
from cycles_device import configure_metal


def run(output):
    scene = bpy.context.scene
    configure_metal(scene)
    scene.render.image_settings.file_format = "PNG"
    scene.render.resolution_percentage = 100
    for frame in (76, 166):
        scene.frame_set(frame)
        scene.render.filepath = str(output / f"native-{frame:04d}.png")
        bpy.ops.render.render(write_still=True)


if __name__ == "__main__":
    run(Path(sys.argv[sys.argv.index("--") + 1]))
