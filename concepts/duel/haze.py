"""Locally lit atmosphere and deterministic expanding contact dust."""

from math import cos, sin, tau
import random

import bpy

from animatic_clock import revised_frame
from performance import marks


def scatter(name, strength, tint, forward=.28, wisps=False):
    material = bpy.data.materials.new(name)
    material.use_nodes = True
    nodes = material.node_tree.nodes
    links = material.node_tree.links
    nodes.remove(nodes.get("Principled BSDF"))
    fog = nodes.new("ShaderNodeVolumeScatter")
    fog.inputs["Color"].default_value = (*tint, 1)
    fog.inputs["Density"].default_value = strength
    fog.inputs["Anisotropy"].default_value = forward
    links.new(fog.outputs[0], nodes.get("Material Output").inputs["Volume"])
    if not wisps:
        return material, None

    generated = nodes.new("ShaderNodeTexCoord").outputs["Generated"]
    distance = nodes.new("ShaderNodeVectorMath")
    distance.operation = "DISTANCE"
    links.new(generated, distance.inputs[0])
    distance.inputs[1].default_value = (.5, .5, .5)
    edge = nodes.new("ShaderNodeMapRange")
    edge.interpolation_type = "SMOOTHSTEP"
    links.new(distance.outputs["Value"], edge.inputs["Value"])
    edge.inputs["From Min"].default_value = .18
    edge.inputs["From Max"].default_value = .48
    edge.inputs["To Min"].default_value = 1
    edge.inputs["To Max"].default_value = 0

    noise = nodes.new("ShaderNodeTexNoise")
    links.new(generated, noise.inputs["Vector"])
    noise.inputs["Scale"].default_value = 4
    noise.inputs["Detail"].default_value = 2
    texture = nodes.new("ShaderNodeMath")
    texture.operation = "MULTIPLY"
    links.new(noise.outputs["Fac"], texture.inputs[0])
    links.new(edge.outputs[0], texture.inputs[1])

    density = nodes.new("ShaderNodeValue")
    density.label = "Timed density"
    density.outputs[0].default_value = strength
    scaled = nodes.new("ShaderNodeMath")
    scaled.operation = "MULTIPLY"
    links.new(texture.outputs[0], scaled.inputs[0])
    links.new(density.outputs[0], scaled.inputs[1])
    links.new(scaled.outputs[0], fog.inputs["Density"])
    return material, density.outputs[0]


def atmosphere():
    # Keep the light key and performers in front of the haze layer.
    bpy.ops.mesh.primitive_cube_add(size=2, location=(0, 8, 7))
    haze = bpy.context.object
    haze.name = "Suspended particles in the arcade light"
    haze.scale = (18, 6, 7.15)
    material, _ = scatter("Arena air", .011, (.92, .76, .55), .14)
    haze.data.materials.append(material)


def plume(center, start, size, rng, count, label):
    for i in range(count):
        angle = tau * i / count + rng.uniform(-.45, .45)
        rise = rng.uniform(.09, .27) * size
        speed = rng.uniform(.14, .46) * size
        onset = start + rng.randint(0, 2)
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=2, radius=1)
        puff = bpy.context.object
        puff.name = f"{label} at {start:03d} • drifting sand"
        material, density = scatter("Ground dust", 0, (.78, .53, .26), .23, wisps=True)
        puff.data.materials.append(material)
        for t in (-1, 0, 2, 5, 10, 17, 26, 38):
            age = max(t, 0) / 24
            sx = (.041 + .26 * age**.7) * size
            sy = sx * .71
            sz = sx * .5
            puff.scale = (sx, sy, sz)
            puff.location = (
                center[0] + cos(angle) * speed * age**.64 + .13 * age,
                center[1] + sin(angle) * speed * age**.64,
                -.019 + rise * age**.72,
            )
            active_density = min(7, .026 * size**3 / (sx * sy * sz))
            density.default_value = active_density if 0 < t < 38 else 0
            density.keyframe_insert("default_value", frame=onset + t)
            puff.keyframe_insert("location", frame=onset + t)
            puff.keyframe_insert("scale", frame=onset + t)
        # Cull wisps once their opacity is zero to keep BVH and volume traversal small.
        for frame, hidden in ((1, True), (onset - 1, False), (onset + 39, True)):
            puff.hide_render = hidden
            puff.keyframe_insert("hide_render", frame=frame)


def build(cues):
    scene = bpy.context.scene
    atmosphere()
    rng = random.Random(741)
    scene.frame_set(cues["knee"])
    knee = scene.objects["Calf"].matrix_world.translation
    plume(knee, cues["knee"], 1.05, rng, 7, "Knee landing")

    for bronze in (True, False):
        name = "Bronze" if bronze else "Iron"
        root = scene.objects[name]
        feet = sorted((obj for obj in root.children if obj.name.split(".")[0] == "Sandal"), key=lambda obj: obj.name)
        for foot, steps in zip(feet, marks(bronze)):
            for (_, before), (baseline, after) in zip(steps, steps[1:]):
                if before == after:
                    continue
                frame = revised_frame(baseline, cues)
                scene.frame_set(frame)
                contact = foot.matrix_world.translation
                plume(contact, frame, .47 if baseline < 114 else .65, rng, 3, name + " footfall")
    scene.frame_set(1)
