"""Check finished sandal continuity in the reopened editable scene."""

import bpy
from mathutils import Vector


def inspect_sandals():
    scene = bpy.context.scene
    scene.frame_set(166)
    for name in ("Bronze", "Iron"):
        root = scene.objects[name]
        for foot in (obj for obj in root.children if obj.name.split(".")[0] == "Sandal"):
            sole = next(obj for obj in foot.children if obj.name.startswith("Leather sandal sole"))
            pad = next((obj for obj in foot.children if obj.name == "Padded leather insole"
                        or obj.name.startswith("Padded leather insole.")), None)
            assert pad is not None, f"{name}, {foot.name} has no insole bridging the sole and foot"
            up = Vector((0, 0, 1))
            for x in (.035, .08, .125, .150):
                start = Vector((x, 0, -.10))
                def hit(obj, origin, ray):
                    transform = obj.matrix_world.inverted()
                    start_local = transform @ (foot.matrix_world @ origin)
                    ray_local = transform.to_3x3() @ foot.matrix_world.to_3x3() @ ray
                    ok, vertex, _, _ = obj.ray_cast(start_local, ray_local)
                    return (foot.matrix_world.inverted() @ (obj.matrix_world @ vertex)).z if ok else None
                sole_top = hit(sole, Vector((x, 0, .009)), -up)
                pad_bottom = hit(pad, start, up)
                pad_top = hit(pad, Vector((x, 0, .009)), -up)
                assert None not in (sole_top, pad_bottom, pad_top)
                assert pad_bottom < sole_top < pad_top, (foot.name, x, sole_top, pad_bottom, pad_top)
                skin = [obj for obj in foot.children if obj.type == "MESH" and obj.active_material
                        and "skin" in obj.active_material.name]
                bottoms = [height for obj in skin if (height := hit(obj, start, up)) is not None]
                assert bottoms and min(bottoms) < pad_top, (foot.name, x, bottoms, pad_top)
            print(f"{name} {foot.name} supports the foot across four insole samples")


if __name__ == "__main__":
    inspect_sandals()
