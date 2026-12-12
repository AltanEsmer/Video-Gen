"""Select the local Cycles Metal device in this Blender process."""

import bpy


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


