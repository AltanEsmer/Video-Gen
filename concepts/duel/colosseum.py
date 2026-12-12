"""Production stage in the approved animatic's coordinates."""

from math import cos, exp, pi, sin, tau
from random import Random

import bpy
from mathutils import Vector

from arena import Batch, arena, daylight, material


def radial(angle, radius, height):
    return sin(angle) * radius, cos(angle) * radius, height


class FigureMesh:
    """One material batch with two phase-shifted displacement shapes."""

    def __init__(self):
        self.batch = Batch()
        self.shift_a = []
        self.shift_b = []

    def section(self, rows, angle, radius, phase, amplitude):
        self.batch.bridge([
            [radial(angle + (x + width * cos(t * tau / 8)) / radius,
                    radius + y + depth * sin(t * tau / 8), z) for t in range(8)]
            for x, y, z, width, depth in rows
        ])
        for _ in rows:
            self.shift_a.extend([(amplitude * sin(phase), amplitude * cos(phase) * .4)] * 8)
            self.shift_b.extend([(amplitude * cos(phase), -amplitude * sin(phase) * .4)] * 8)

    def finish(self, mat):
        obj = self.batch.obj(mat.name, mat)
        for polygon in obj.data.polygons:
            polygon.use_smooth = len(polygon.vertices) == 4
        obj.shape_key_add(name="Rest")
        for label, offsets, first in (
            ("Crowd swell", self.shift_a, 0), ("Crowd response", self.shift_b, pi / 2)
        ):
            key = obj.shape_key_add(name=label)
            key.slider_min = -1
            for point, (x, z) in zip(key.data, offsets):
                point.co.x += x
                point.co.z += z
            for frame in range(1, 196, 4):
                time = (frame - 1) / 24
                loud = .17 + .64 / (1 + exp(-(time - 6.7) * 7))
                key.value = loud * sin(tau * .82 * time + first)
                key.keyframe_insert("value", frame=frame)


def spectators():
    rng = Random(878)
    uniform = rng.uniform
    robes = [
        material("Woven spectator tunic", color, grain=.003, scale=44)
        for color in ((.33,.23,.14),(.50,.37,.22),(.40,.27,.25),(.31,.37,.32),
                      (.28,.22,.21),(.49,.43,.32),(.28,.155,.095),(.57,.48,.37),
                      (.49,.32,.14),(.31,.33,.41),(.42,.33,.24))
    ]
    skin = [material("Spectator skin", color) for color in
            ((.35,.17,.085),(.22,.094,.051),(.53,.295,.176),(.41,.236,.127))]
    hair = [material("Spectator hair", color) for color in
            ((.071,.048,.03),(.13,.089,.056),(.29,.191,.11),(.22,.181,.137))]
    batches = {mat: FigureMesh() for mat in robes + skin + hair}

    for row in range(14):
        radius, height = 16 + row * .81, 2.45 + row * .54
        count = int(tau * radius / .61)
        for seat in range(count):
            angle = tau * seat / count + (row % 2 * .31 + uniform(-.1,.1)) / radius
            if (angle * 20 / tau) % 1 < .105 or rng.random() < .09:
                continue
            if 1.8 < angle < 4.5:
                continue
            d = radius + uniform(.23,.58)
            torso = rng.choice(robes)
            face = rng.choice(skin)
            head = rng.choice(hair)
            standing = rng.random() < .19
            full = uniform(.88,1.14)
            width = uniform(.175,.252)
            h = height + (.58 if standing else .28) * full
            neck = h + .55 * full
            tilt = uniform(-.09,.09)
            phase = uniform(0,tau)
            amp = uniform(.025,.073)

            def shape(mat, rows, movement=1):
                batches[mat].section(rows, angle, d, phase, amp * movement)

            shape(torso, [(0,0,h-.23,width*.83,.139),(0,0,h,width,.16),
                          (tilt,-.02,neck-.12,width,.117),
                          (tilt,-.048,neck,.09,.08)], .62)
            shape(face, [(tilt,-.07,neck-.041,.063,.071),(tilt,-.077,neck+.045,.089,.092),
                         (tilt,-.078,neck+.14,.101,.091),(tilt,-.065,neck+.215,.071,.07)])
            shape(head, [(tilt,-.035,neck+.102,.102,.083),(tilt,-.05,neck+.195,.103,.089),
                         (tilt,-.06,neck+.233,.062,.061)])
            for side in (-1, 1):
                x = side * width
                knee = height + (.31 if standing else .13) * full
                shape(torso, [(x*.48,-.22,height-.04,.073,.07),
                              (x*.48,-.22,knee,.103,.105),(x*.43,-.04,h,.106,.114)], .17)
                raised = rng.random() < (.24 if standing else .07)
                elbow = neck + uniform(-.21,.02) if raised else neck - uniform(.28,.39)
                wrist = elbow + uniform(.10,.31) if raised else h + uniform(.04,.19)
                hand_x = x + side * uniform(.04,.195)
                shape(torso, [(hand_x,-.21,elbow,.061,.064),(x,-.08,neck-.13,.081,.09)], .86)
                shape(face, [(hand_x,-.21,elbow,.067,.058),(hand_x+side*.053,-.29,wrist,.031,.034),
                             (hand_x+side*.088,-.312,wrist+.065,.041,.039)], 1.7 if raised else .78)

    for mat, builder in batches.items():
        builder.finish(mat)


def architectural_detail():
    """Add stone joints, aisle stairs and cloth on independent editable objects."""
    rng = Random(411)
    ochre = material("Weathered ochre ornament", (.44,.257,.087), metal=.17, rough=.61)
    iron = material("Oxidized mast fitting", (.126,.082,.043), rough=.64)
    cloth = material("Dyed red wool", (.37,.037,.019), grain=.002, scale=52)
    lime = material("Weathered limestone ledges", (.47,.384,.272), grain=.025, scale=8)
    dark = material("Recessed masonry joints", (.234,.173,.102), grain=.012, scale=4)
    ledges, joints, supports, finials = Batch(), Batch(), Batch(), Batch()

    def block(batch, a, b, d, e, low, high):
        batch.bridge([[radial(t, r, h) for t, r in ((a,d),(b,d),(b,e),(a,e))]
                      for h in (low, high)])

    for sector in range(80):
        a = tau * sector / 80
        b = a + tau / 80
        for row in range(4):
            h = .32 + .385 * row
            block(joints, a, b, 14.973, 15, h, h + .012)
            t = a + (b - a) * (.5 if row % 2 else .97)
            block(joints, t, t + .0013, 14.974, 15, h, h + .385)
        block(ledges, a + .005, b - .005, 14.922, 15, 2.10, 2.142)
    for sector in range(20):
        angle = tau * sector / 20
        for row in range(14):
            d, h = 16 + row * .81, 2.45 + row * .54
            for step in (0, 1, 2):
                block(ledges, angle - .012, angle + .012, d + step * .27,
                      d + (step + 1) * .27, h, h + .044 + step * .164)
        block(supports, angle-.002, angle+.002, 14.74, 14.82, 2.44, 6.33)
        block(finials, angle-.031, angle+.031, 14.61,14.7,6.14,6.21)
        block(finials, angle-.004, angle+.004,14.61,14.79,6.28,6.42)

        if 1.8 < angle < 4.5:
            continue
        banner = Batch()
        phase = rng.uniform(0, tau)
        for y in range(17):
            t = y / 16
            banner.v.extend(
                radial(angle + (j / 16 - .5) * .055,
                       14.654 + sin(j/16 * tau * 2.5) * .069 * (.12 + t),
                       6.16 - 2.33 * t + abs(j / 16 - .5) * .29 * t**8)
                for j in range(17)
            )
        banner.f = [(i,i+1,i+18,i+17) for i in range(272) if i % 17 < 16]
        obj = banner.obj("Suspended wool banner", cloth)
        obj.data.materials.append(ochre)
        for polygon in obj.data.polygons:
            index = polygon.vertices[0]
            col, row = index % 17, index // 17
            polygon.use_smooth = True
            if col in (1, 14) or row in (1, 14) or (abs(col-7.5) + abs(row-7) < 3.8):
                polygon.material_index = 1
        obj.shape_key_add(name="Rest")
        wave = obj.shape_key_add(name="Cloth ripple")
        wave.slider_min = -1
        for i, point in enumerate(wave.data):
            dx = .075 * (i // 17 / 16)**1.4 * cos(i % 17 * .31)
            point.co.x += dx * sin(angle)
            point.co.y += dx * cos(angle)
        for frame in range(1, 196, 6):
            wave.value = sin(frame / 24 * tau * .68 + phase)
            wave.keyframe_insert("value", frame=frame)

    for sector in range(36):
        angle = tau * sector / 36
        block(supports, angle-.003,angle+.003,27.3,27.5,19,23.5)
        for height in (18.94,19.05,19.93):
            block(finials, angle-.007,angle+.007,27.22,27.52,height,height+.08)

    for batch, mat in ((ledges,lime),(joints,dark),(supports,iron),(finials,ochre)):
        batch.obj(mat.name, mat)


def add_atmospheric_perspective(mat):
    tree = mat.node_tree
    bs = tree.nodes.get("Principled BSDF")
    base = bs.inputs["Base Color"]
    depth = tree.nodes.new("ShaderNodeCameraData")
    fade = tree.nodes.new("ShaderNodeMapRange")
    fade.inputs["From Min"].default_value = 10
    fade.inputs["From Max"].default_value = 40
    fade.inputs["To Max"].default_value = .17
    blend = tree.nodes.new("ShaderNodeMixRGB")
    blend.inputs[2].default_value = (.58,.44,.28,1)
    if base.is_linked:
        tree.links.new(base.links[0].from_socket, blend.inputs[1])
    else:
        blend.inputs[1].default_value = base.default_value
    tree.links.new(depth.outputs["View Distance"], fade.inputs[0])
    tree.links.new(fade.outputs[0], blend.inputs[0])
    tree.links.new(blend.outputs[0], base)


def detail_sand():
    ground = bpy.data.objects["Raked sand"]
    fine_sand = ground.active_material.copy()
    ground.data.materials[0] = fine_sand
    tree = fine_sand.node_tree
    bs = tree.nodes.get("Principled BSDF")
    source = bs.inputs["Base Color"].links[0].from_socket
    coord = tree.nodes.new("ShaderNodeTexCoord")
    coarse = tree.nodes.new("ShaderNodeTexNoise")
    coarse.inputs["Scale"].default_value = 1.45
    coarse.inputs["Detail"].default_value = 3
    shades = tree.nodes.new("ShaderNodeValToRGB")
    shades.color_ramp.elements[0].color = (.54,.48,.41,1)
    shades.color_ramp.elements[1].color = (1,1,1,1)
    mix = tree.nodes.new("ShaderNodeMixRGB")
    mix.blend_type = "MULTIPLY"
    mix.inputs[0].default_value = .53
    tree.links.new(coord.outputs["Object"], coarse.inputs["Vector"])
    tree.links.new(coarse.outputs[0], shades.inputs[0])
    tree.links.new(source, mix.inputs[1])
    tree.links.new(shades.outputs[0], mix.inputs[2])
    tree.links.new(mix.outputs[0], bs.inputs["Base Color"])


def build():
    """Create the stage and active camera expected by the shared shot builder."""
    prior = set(bpy.data.objects)
    arena()
    for obj in set(bpy.data.objects) - prior:
        if obj.name.startswith(("Tunic", "Spectator", "Cedar", "Madder lake", "Ochre")):
            bpy.data.objects.remove(obj, do_unlink=True)
    spectators()
    architectural_detail()
    detail_sand()
    for mat in {mat for obj in set(bpy.data.objects) - prior if obj.type == "MESH"
                for mat in obj.data.materials if mat}:
        if not mat.name.startswith("Dust"):
            add_atmospheric_perspective(mat)
    daylight()
    sun = bpy.data.objects["Late afternoon"]
    sun.rotation_euler = Vector((.86,-.42,-.73)).to_track_quat("-Z","Y").to_euler()
    sun.data.energy = 7.6
    sun.data.angle = .035
    sky = bpy.context.scene.world.node_tree.nodes.get("Background")
    sky.inputs["Strength"].default_value = .64
