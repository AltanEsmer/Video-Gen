"""Render independent hero samples against the approved arena light."""

from pathlib import Path
import sys

import bpy
from mathutils import Vector

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))

import actors
import arena
from feasibility import configure_metal, still
from performers import gear
from tracking import track


def build_cast(output):
    for obj in tuple(bpy.data.objects):
        bpy.data.objects.remove(obj, do_unlink=True)
    # A local sand floor receives the approved directional light.
    bpy.ops.mesh.primitive_plane_add(size=24)
    floor = bpy.context.object
    floor.name = "Neutral sand for cast appraisal"
    floor.data.materials.append(arena.material("Sand", (.43, .29, .15), rough=.94, grain=.003, scale=44))
    arena.daylight()
    actors.cast(make_gear=gear)
    track(wide=False)
    lens = bpy.context.scene.camera.data
    for frame, length in ((46, 41), (49, 41), (70, 34), (87, 41), (97, 41)):
        lens.lens = length
        lens.keyframe_insert("lens", frame=frame)

    scene = bpy.context.scene
    configure_metal(scene)
    scene.frame_start = 1
    scene.frame_end = 192
    scene.render.fps = 24
    scene.render.fps_base = 1
    scene.render.image_settings.file_format = "PNG"
    scene.render.use_persistent_data = True
    scene.cycles.samples = 8
    scene.frame_set(28)
    bpy.ops.wm.save_as_mainfile(filepath=str(output / "production-cast.blend"), compress=True)
    return scene


def run(output):
    scene = build_cast(output)
    original_camera = scene.camera
    scene.render.resolution_x = 3840
    scene.render.resolution_y = 2160
    scene.cycles.samples = 12
    scene.frame_set(28)
    portrait_camera = bpy.data.objects.new("Inspection portrait", bpy.data.cameras.new("Portrait"))
    bpy.context.collection.objects.link(portrait_camera)
    scene.camera = portrait_camera
    for name in ("Bronze", "Iron"):
        master = bpy.data.objects[name]
        head = next(obj for obj in master.children_recursive if obj.name.startswith("Helmet and face"))
        point = head.matrix_world.translation + Vector((0, 0, -.085))
        view = (1.55, -1.60, .01) if name == "Bronze" else (-1.82, 1.50, .09)
        portrait_camera.location = point + Vector(view)
        portrait_camera.rotation_euler = (point - portrait_camera.location).to_track_quat("-Z", "Y").to_euler()
        portrait_camera.data.lens = 96
        portrait_camera.data.dof.use_dof = True
        portrait_camera.data.dof.focus_distance = (point - portrait_camera.location).length
        portrait_camera.data.dof.aperture_fstop = 5.6
        still(scene, 28, output / f"{name.lower()}-frame-28-4k.png")

    scene.camera = original_camera
    scene.render.resolution_x = 768
    scene.render.resolution_y = 432
    scene.cycles.samples = 4
    scene.frame_start = 67
    scene.frame_end = 78
    scene.render.filepath = str(output / "motion-")
    bpy.ops.render.render(animation=True)


if __name__ == "__main__":
    run(Path(sys.argv[sys.argv.index("--") + 1]))
