"""Save a reusable arena stage and measure a still and a short motion sample."""

from pathlib import Path
import sys
import time

import bpy

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
import actors
import arena


def configure_metal(scene):
    preferences = bpy.context.preferences.addons["cycles"].preferences
    preferences.compute_device_type = "METAL"
    preferences.refresh_devices()
    devices = [device for device in preferences.devices if device.type == "METAL"]
    if not devices:
        raise RuntimeError("The feasibility benchmark requires a Cycles Metal device.")
    for device in preferences.devices:
        device.use = device.type == "METAL"
    scene.cycles.device = "GPU"
    print("Metal devices:", ", ".join(device.name for device in devices), flush=True)


def still(scene, frame, destination):
    scene.frame_set(frame)
    scene.render.filepath = str(destination)
    started = time.monotonic()
    bpy.ops.render.render(write_still=True)
    return time.monotonic() - started


def run(output):
    for obj in tuple(bpy.data.objects):
        bpy.data.objects.remove(obj, do_unlink=True)

    arena.arena()
    arena.daylight()
    actors.cast()

    scene = bpy.context.scene
    configure_metal(scene)
    scene.render.fps = 24
    scene.render.fps_base = 1
    scene.frame_start = 1
    scene.frame_end = 192
    scene.render.image_settings.file_format = "PNG"
    scene.render.resolution_percentage = 100
    scene.render.resolution_x = 3840
    scene.render.resolution_y = 2160
    scene.cycles.samples = 16
    scene.frame_set(28)
    bpy.ops.wm.save_as_mainfile(filepath=str(output / "feasibility.blend"), compress=True)
    seconds = still(scene, 28, output / "frame-0028-4k.png")
    print(f"4K frame 28 at 16 samples: {seconds:.3f} seconds", flush=True)

    scene.render.resolution_x = 768
    scene.render.resolution_y = 432
    scene.cycles.samples = 4
    scene.frame_start = 24
    scene.frame_end = 35
    scene.render.filepath = str(output / "frame-")
    scene.render.use_persistent_data = True
    started = time.monotonic()
    bpy.ops.render.render(animation=True)
    print(f"Motion sample frames 24–35 at 4 samples: {time.monotonic() - started:.3f} seconds", flush=True)


if __name__ == "__main__":
    run(Path(sys.argv[sys.argv.index("--") + 1]))
