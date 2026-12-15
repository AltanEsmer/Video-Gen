"""Audit the evaluated production shot in a clean Blender process."""

from math import isfinite
import os

import bpy
from bpy_extras.object_utils import world_to_camera_view
from mathutils import Vector

CUES = {"clash": 76, "bash": 116, "knee": 160}
CONTACTS = (76, 116, 160, 166)


def project_bounds(scene, objects, graph):
    for source in objects:
        obj = source.evaluated_get(graph)
        for corner in obj.bound_box:
            yield world_to_camera_view(scene, scene.camera, obj.matrix_world @ Vector(corner))


def fingerprint(scene, frame, animated, cloth, wisps):
    scene.frame_set(frame)
    matrices = tuple(tuple(matrix_value for row in obj.matrix_world for matrix_value in row)
                     for obj in animated)
    densities = tuple(node.outputs[0].default_value for node in wisps)
    cloth_shape = tuple(shape.value for shape in cloth)
    return matrices, densities, cloth_shape


def run():
    scene = bpy.context.scene
    assert (scene.frame_start, scene.frame_end, scene.render.fps, scene.render.fps_base) == (1, 192, 24, 1)
    assert (scene.render.resolution_x, scene.render.resolution_y) == (3840, 2160)
    assert scene.render.resolution_percentage == 100
    assert scene.render.use_motion_blur
    assert {marker.name: marker.frame for marker in scene.timeline_markers} == CUES
    assert scene.camera and len([obj for obj in scene.objects if obj.type == "CAMERA"]) == 1
    assert not bpy.data.libraries
    assert not [image for image in bpy.data.images if image.source == "FILE" and not image.packed_file]
    assert not bpy.data.cache_files
    sounds = list(scene.sequence_editor.strips)
    assert len(sounds) == 1 and sounds[0].frame_final_start == 1 and sounds[0].frame_final_end == 193
    assert sounds[0].sound.filepath == "//guide.wav" and os.path.isfile(bpy.path.abspath("//guide.wav"))
    print("Scene clock, single camera, motion blur, cue markers and local audio passed", flush=True)

    sun = scene.objects["Late afternoon"]
    keys = [obj for obj in scene.objects if obj.type == "LIGHT" and obj.data.type == "SUN"]
    assert keys == [sun]
    roots = [scene.objects[name] for name in ("Bronze", "Iron")]
    performers = [obj for root in roots for obj in root.children_recursive if obj.type == "MESH"]
    feet = [obj for root in roots for obj in root.children if obj.name.split(".")[0] == "Sandal"]
    soles = [next(obj for obj in foot.children if obj.name.startswith("Leather sandal sole")) for foot in feet]
    cloth = [obj.data.shape_keys.key_blocks[1] for obj in performers if obj.data.shape_keys]
    dust = [obj for obj in scene.objects if "drifting sand" in obj.name]
    dust_nodes = [next(node for node in obj.active_material.node_tree.nodes if node.label == "Timed density")
                  for obj in dust]
    assert cloth and dust
    scene.frame_set(1)
    sun_rotation = sun.matrix_world.to_quaternion()
    camera_positions = []
    screen = [1.0, 0.0, 1.0, 0.0]
    floor = 0.0
    contacts = []
    min_leg = {}
    counts = {}
    knee_counts = {}
    for frame in range(1, 193):
        scene.frame_set(frame)
        graph = bpy.context.evaluated_depsgraph_get()
        assert sun_rotation.rotation_difference(sun.matrix_world.to_quaternion()).angle < 1e-5
        camera_positions.append(scene.camera.matrix_world.translation.copy())
        for point in project_bounds(scene, performers, graph):
            assert all(isfinite(x) for x in point)
            assert point.z > 0
            screen[0] = min(screen[0], point.x)
            screen[1] = max(screen[1], point.x)
            screen[2] = min(screen[2], point.y)
            screen[3] = max(screen[3], point.y)
        feet_z = [
            min((obj.matrix_world @ vertex.co).z for vertex in obj.data.vertices)
            for ref in soles if (obj := ref.evaluated_get(graph))
        ]
        floor = min(floor, *feet_z)
        contacts.append(sum(z <= .005 for z in feet_z))
        if frame in (159, 160, 161, 170, 192):
            knee = scene.objects["right leg continuous skin"].evaluated_get(graph)
            min_leg[frame] = min((knee.matrix_world @ vertex.co).z for vertex in knee.data.vertices)
        if frame in (159, 160, 166, 188):
            active = [obj for obj, node in zip(dust, dust_nodes)
                      if not obj.hide_render and node.outputs[0].default_value > 1e-5]
            counts[frame] = len(active)
            knee_counts[frame] = sum(obj.name.startswith("Knee landing") for obj in active)
        if frame % 24 == 0:
            print(f"Evaluated frames 1 through {frame}", flush=True)

    travel = [(b-a).length for a,b in zip(camera_positions, camera_positions[1:])]
    print(f"Camera step range {min(travel):.4f} to {max(travel):.4f} m per frame", flush=True)
    assert 0 < min(travel) and max(travel) < .20
    print("Performer camera bounds", [round(v, 4) for v in screen], flush=True)
    assert min(screen[0], screen[2]) > 0 and max(screen[1], screen[3]) < 1
    print(f"Lowest outsole {floor:.4f} m and at least {min(contacts)} planted outsoles per frame", flush=True)
    assert floor > -.012 and min(contacts) >= 1
    print("Bronze right knee height in meters", min_leg, flush=True)
    assert min_leg[159] > -.002 and all(-.006 < min_leg[f] < .004 for f in (160, 161, 170, 192))
    print("Visible active dust by frame", counts, flush=True)
    print("Visible active knee dust by frame", knee_counts, flush=True)
    assert knee_counts[159] == knee_counts[160] == 0
    assert knee_counts[166] == 7 and counts[188] <= counts[166]

    animated = [scene.camera, sun, *feet, *dust]
    baseline = {f: fingerprint(scene, f, animated, cloth, dust_nodes) for f in CONTACTS}
    for frame in reversed(CONTACTS):
        assert fingerprint(scene, frame, animated, cloth, dust_nodes) == baseline[frame]
    print("Repeated camera, sun, feet, fabric shape and dust-density evaluations matched", flush=True)


if __name__ == "__main__":
    run()
