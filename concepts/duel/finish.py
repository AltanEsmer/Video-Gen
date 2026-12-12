"""Apply the final picture treatment while preserving the approved cues."""

from math import exp, sin

import bpy

from actors import band, oval, shape
from haze import build as build_haze
from performers import stroke


def color_grade(scene):
    tree = bpy.data.node_groups.new("Restrained finishing grade", "CompositorNodeTree")
    tree.interface.new_socket(name="Image", in_out="OUTPUT", socket_type="NodeSocketColor")
    scene.compositing_node_group = tree
    source = tree.nodes.new("CompositorNodeRLayers")
    tone = tree.nodes.new("CompositorNodeHueSat")
    tone.inputs["Saturation"].default_value = .92
    output = tree.nodes.new("NodeGroupOutput")
    tree.links.new(source.outputs["Image"], tone.inputs["Image"])
    tree.links.new(tone.outputs[0], output.inputs["Image"])
    scene.render.use_compositing = True


def cloth_response(scene, cues):
    events = (cues["clash"], cues["bash"], cues["knee"])
    for actor in ("Bronze", "Iron"):
        root = scene.objects[actor]
        tabs = [obj for obj in root.children_recursive if obj.name.startswith("Pteruges")]
        for index, tab in enumerate(tabs):
            panels = [
                obj.data.shape_keys for obj in tab.children
                if obj.type == "MESH" and obj.data.shape_keys
            ]
            if not panels:
                continue
            keys = panels[0]
            keys.animation_data_clear()
            flex = keys.key_blocks["Wind and leg motion"]
            phase = index * .71
            for frame in range(1, 193, 2):
                gait = .12 * sin(frame * .27 + phase) * exp(-((frame - 30) / 30)**2)
                settle = 0
                for event, force in zip(events, (.16, .29, .41)):
                    lag = frame - event
                    if lag >= 0:
                        settle += force * sin(lag * .32) * exp(-lag / 9)
                last_breath = .023 * sin(frame * .16 + phase)
                flex.value = max(0, min(1, .21 + gait + settle + last_breath))
                flex.keyframe_insert("value", frame=frame)


def connect_sandals(scene):
    for name in ("Bronze", "Iron"):
        root = scene.objects[name]
        for foot in (obj for obj in root.children if obj.name.split(".")[0] == "Sandal"):
            sole = next(obj for obj in foot.children if obj.name.startswith("Leather sandal sole"))
            leather = sole.data.materials[0]
            # Fill the space above the outsole through the arch and forefoot.
            pad = oval(foot, leather, (.052, 0, -.053), (.136, .056, .013))
            pad.name = "Padded leather insole"
            ankle = shape(foot, leather, [
                (-.032, .040, .038, .015), (-.004, .041, .037, .008),
                (.018, .038, .034, .002), (.050, .036, .032), (.067, .035, .031),
            ])
            ankle.name = "Leather padded ankle wrap"
            for z in (.013, .036, .055):
                band(foot, leather, z, .011, .0385, .035)
            for sign in (-1, 1):
                stroke("Ankle binding to sandal", foot, leather,
                       ((.095, sign * .042, -.045), (.046, sign * .042, -.015),
                        (.008, sign * .037, .037), (-.021, sign * .028, .052)), .0052)


def apply(scene, cues):
    connect_sandals(scene)
    cloth_response(scene, cues)
    build_haze(cues)
    color_grade(scene)
    scene.render.resolution_x = 3840
    scene.render.resolution_y = 2160
    scene.render.use_motion_blur = True
    scene.render.motion_blur_shutter = .45
    scene.camera.data.dof.aperture_fstop = 1.05
    scene.cycles.samples = 5
    scene.cycles.use_denoising = True
    scene.cycles.use_animated_seed = False
    scene.cycles.seed = 711
    scene.cycles.volume_step_rate = 1.5
    scene.view_settings.look = "AgX - Medium High Contrast"
    scene.view_settings.exposure = .20
    scene["duel_finishing"] = True
