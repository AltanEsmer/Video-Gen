"""Verify the settings and timed finishing controls on the saved local scene."""

from pathlib import Path

import bpy

scene = bpy.context.scene
assert (scene.frame_start, scene.frame_end, scene.render.fps) == (1, 192, 24)
assert (scene.render.resolution_x, scene.render.resolution_y, scene.render.resolution_percentage) == (3840, 2160, 100)
assert scene.render.use_motion_blur and abs(scene.render.motion_blur_shutter - .45) < 1e-5
assert scene.cycles.samples == 5 and scene.cycles.use_denoising and not scene.cycles.use_animated_seed
assert scene.render.engine == "CYCLES" and scene.cycles.device == "GPU"
assert scene.compositing_node_group is not None
assert scene.camera.data.dof.use_dof and abs(scene.camera.data.dof.aperture_fstop - 1.05) < 1e-5
assert {mark.name: mark.frame for mark in scene.timeline_markers} == {"clash": 76, "bash": 116, "knee": 160}

assert len([obj for obj in scene.objects if obj.name.startswith("Leather padded ankle wrap")]) == 4
dust = [obj for obj in scene.objects if obj.name.startswith("Knee landing")]
assert len(dust) == 7
assert any("footfall" in obj.name for obj in scene.objects)
assert "Suspended particles in the arcade light" in scene.objects
scene.frame_set(166)
assert all(not obj.hide_render for obj in dust)

scene.frame_set(1)
assert all(obj.hide_render for obj in dust)

sound = scene.sequence_editor.strips[0].sound
assert sound.filepath == "//guide.wav" and Path(bpy.path.abspath(sound.filepath)).is_file()
print("Verified 4K scene settings, fixed cues, local audio, ankle bindings and timed dust visibility.")
