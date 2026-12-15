"""Check the saved cast rig and the approved scene's world-space control poses."""

from pathlib import Path
import sys

import bpy
from mathutils import Vector

CHECK_FRAMES = (1, 28, 67, 76, 78, 116, 160, 192)


def controls(scene):
    results = {}
    for frame in CHECK_FRAMES:
        scene.frame_set(frame)
        for name in ("Bronze", "Iron"):
            root = scene.objects[name]
            for obj in root.children_recursive:
                if obj.type == "EMPTY" and obj.name.startswith(("Thorax", "Helmet and face", "Hand", "Sandal")):
                    results[frame, obj.name] = tuple(round(v, 6) for row in obj.matrix_world for v in row)
    return results


def main():
    cast, approved = map(Path, sys.argv[sys.argv.index("--") + 1:])
    bpy.ops.wm.open_mainfile(filepath=str(approved.resolve()))
    expected = controls(bpy.context.scene)
    bpy.ops.wm.open_mainfile(filepath=str(cast.resolve()))
    scene = bpy.context.scene
    assert (scene.frame_start, scene.frame_end, scene.render.fps) == (1, 192, 24)
    assert controls(scene) == expected
    assert not bpy.data.libraries
    assert all(image.source != "FILE" or image.packed_file for image in bpy.data.images)
    rigs = [obj for obj in scene.objects if obj.type == "ARMATURE"]
    assert len(rigs) == 8
    for frame in CHECK_FRAMES:
        scene.frame_set(frame)
        for rig in rigs:
            for bone in rig.pose.bones:
                control = bone.constraints[0].target.parent
                head = rig.matrix_world @ bone.head
                direction = rig.matrix_world.to_quaternion() @ (bone.tail - bone.head).normalized()
                control_direction = control.matrix_world.to_quaternion() @ Vector((0, 0, 1))
                assert (head - control.matrix_world.translation).length < 1e-5, (frame, rig.name, bone.name)
                assert (direction - control_direction).length < 1e-5, (frame, rig.name, bone.name)
    print("Both performers preserve the approved animation controls and use self-contained deformed skin.")


if __name__ == "__main__":
    main()
