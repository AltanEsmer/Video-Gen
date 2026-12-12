"""Render the verified timeline's Blender scene to a numbered image sequence."""

import os
import runpy
import sys
from pathlib import Path

import bpy

script = Path(os.environ["DUEL_SCENE_SCRIPT"])
if script.is_file():
    runpy.run_path(str(script), run_name="__main__")

scene = bpy.context.scene
if scene.render.engine == "CYCLES" and scene.cycles.device == "GPU":
    sys.dont_write_bytecode = True
    sys.path.insert(0, str(Path(__file__).resolve().parent))
    from cycles_device import configure_metal

    configure_metal(scene)
if scene.camera is None:
    raise ValueError("The scene must have an active camera.")
scene.frame_start = 1
scene.frame_end = 192
scene.frame_step = 1
scene.render.fps = 24
scene.render.fps_base = 1
scene.render.resolution_x = int(os.environ["DUEL_WIDTH"])
scene.render.resolution_y = int(os.environ["DUEL_HEIGHT"])
scene.render.resolution_percentage = 100
if scene.get("duel_finishing") and os.environ.get("DUEL_PROFILE") == "preview":
    scene.cycles.samples = 3
scene.render.pixel_aspect_x = scene.render.pixel_aspect_y = 1
scene.render.image_settings.file_format = "PNG"
scene.render.image_settings.color_mode = "RGB"
scene.render.image_settings.color_depth = "8"
scene.render.filepath = os.environ["DUEL_FRAME_PREFIX"]
scene.render.use_file_extension = True
bpy.ops.render.render(animation=True)
