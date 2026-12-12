"""Original sculpture, skinning and costume surfaces for the production cast."""

from math import cos, exp, pi, sin, tau

import bpy

from actors import band, gear as maquette, oval, parent, shape
from arena import material


def principled(mat):
    return mat.node_tree.nodes.get("Principled BSDF")


def noise(mat, scale, detail, name, stretched=None):
    nodes, links = mat.node_tree.nodes, mat.node_tree.links
    texture = nodes.new("ShaderNodeTexNoise")
    texture.label = name
    texture.inputs["Scale"].default_value = scale
    texture.inputs["Detail"].default_value = detail
    coords = nodes.new("ShaderNodeTexCoord")
    source = coords.outputs["Object"]
    if stretched:
        stretch = nodes.new("ShaderNodeVectorMath")
        stretch.operation = "MULTIPLY"
        stretch.inputs[1].default_value = stretched
        links.new(source, stretch.inputs[0])
        source = stretch.outputs[0]
    links.new(source, texture.inputs["Vector"])
    return texture


def ramp(mat, signal, destination, values):
    node = mat.node_tree.nodes.new("ShaderNodeValToRGB")
    for item, (location, color) in zip(node.color_ramp.elements, values):
        item.position = location
        item.color = color
    mat.node_tree.links.new(signal, node.inputs[0])
    mat.node_tree.links.new(node.outputs[0], destination)


def scalar_ramp(mat, signal, destination, low, high):
    ramp(mat, signal, destination, ((.21, (low, low, low, 1)), (.82, (high, high, high, 1))))


def relief(mat, signal, depth, width):
    shader = principled(mat)
    links = mat.node_tree.links
    bump = mat.node_tree.nodes.new("ShaderNodeBump")
    bump.inputs["Distance"].default_value = depth
    bump.inputs["Strength"].default_value = width
    links.new(signal, bump.inputs["Height"])
    if shader.inputs["Normal"].is_linked:
        links.new(shader.inputs["Normal"].links[0].from_socket, bump.inputs["Normal"])
    links.new(bump.outputs[0], shader.inputs["Normal"])


def skin_surface(bronze):
    base = (.43, .204, .124) if bronze else (.315, .126, .068)
    mat = material("Sun-worn olive skin" if bronze else "Weathered umber skin", base, rough=.53)
    shader = principled(mat)
    shader.inputs["Subsurface Weight"].default_value = .10
    shader.inputs["Subsurface Radius"].default_value = (1, .41, .23)
    shader.inputs["Subsurface Scale"].default_value = .012
    shader.inputs["Coat Roughness"].default_value = .22
    flecks = noise(mat, 14, 4, "Freckles and arena dust")
    pores = noise(mat, 242, 2, "Skin pores")
    ramp(mat, flecks.outputs["Fac"], shader.inputs["Base Color"], (
        (.18, tuple(x * .58 for x in base) + (1,)),
        (.85, tuple(x * 1.18 for x in base) + (1,)),
    ))
    scalar_ramp(mat, pores.outputs["Fac"], shader.inputs["Roughness"], .44, .63)
    sweat = noise(mat, 31, 2, "Sweat patches", (1.3, 1.3, .46))
    scalar_ramp(mat, sweat.outputs["Fac"], shader.inputs["Coat Weight"], .018, .23)
    relief(mat, pores.outputs["Fac"], .00052, .43)
    return mat


def age_costume(base):
    materials = {mat for obj in base.children_recursive if obj.type == "MESH" for mat in obj.data.materials}
    for mat in materials:
        shader = principled(mat)
        label = mat.name
        if label.startswith(("Hammered bronze", "Blued iron", "Burnished rim", "Polished steel")):
            freckle = noise(mat, 12, 4, "Oxidation and handling")
            scratch = noise(mat, 181, 2, "Fine tool and abrasion marks", (1.8, .11, 1.2))
            scalar_ramp(mat, freckle.outputs["Fac"], shader.inputs["Roughness"], .31, .62)
            scalar_ramp(mat, freckle.outputs["Fac"], shader.inputs["Metallic"], .67, .96)
            relief(mat, scratch.outputs["Fac"], .0011, .26)
        elif label.startswith(("Oxide red", "Chestnut", "Leather")):
            cloth = label.startswith("Oxide red")
            fibres = noise(mat, 175 if cloth else 119, 2, "Fibres" if cloth else "Cracked leather", (1.1, 1, .12) if cloth else None)
            scalar_ramp(mat, fibres.outputs["Fac"], shader.inputs["Roughness"], .58, .90)
            relief(mat, fibres.outputs["Fac"], .0008 if cloth else .0012, .43)
            if cloth:
                shader.inputs["Sheen Weight"].default_value = .22


def mesh(name, parent_obj, mat, vertices, faces, smooth=True):
    data = bpy.data.meshes.new(name)
    data.from_pydata(vertices, [], faces)
    data.materials.append(mat)
    obj = bpy.data.objects.new(name, data)
    bpy.context.collection.objects.link(obj)
    obj.parent = parent_obj
    for polygon in data.polygons:
        polygon.use_smooth = smooth
    return obj


def stroke(name, root, mat, coords, radius):
    data = bpy.data.curves.new(name, "CURVE")
    data.dimensions = "3D"
    data.bevel_depth = radius
    data.bevel_resolution = 2
    spline = data.splines.new("BEZIER")
    spline.bezier_points.add(len(coords) - 1)
    for point, coord in zip(spline.bezier_points, coords):
        point.co = coord
        point.handle_left_type = point.handle_right_type = "AUTO"
    obj = bpy.data.objects.new(name, data)
    bpy.context.collection.objects.link(obj)
    obj.parent = root
    data.materials.append(mat)
    return obj


def deformable_skin(base, label, material, controls, lengths, profile):
    """Skin one continuous limb over both original joint controls."""
    armature = bpy.data.armatures.new(label)
    rig = bpy.data.objects.new(label, armature)
    bpy.context.collection.objects.link(rig)
    rig.parent = base
    bpy.context.view_layer.objects.active = rig
    rig.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    offsets = (0, lengths[0])
    for name, height, length in zip(("Upper", "Lower"), offsets, lengths):
        bone = armature.edit_bones.new(name)
        bone.head = (0, 0, height)
        bone.tail = (0, 0, height + length)
    bpy.ops.object.mode_set(mode="OBJECT")
    rig.select_set(False)
    for name, control in zip(("Upper", "Lower"), controls):
        target = parent(f"{label} {name} attachment", control)
        target.rotation_euler.x = pi / 2
        constraint = rig.pose.bones[name].constraints.new("COPY_TRANSFORMS")
        constraint.target = target

    volume = shape(base, material, profile, n=40)
    volume.name = label + " continuous skin"
    subsurf = volume.modifiers.new("Smooth anatomical surface", "SUBSURF")
    subsurf.levels = 1
    subsurf.render_levels = 2
    joint = lengths[0]
    upper = volume.vertex_groups.new(name="Upper")
    lower = volume.vertex_groups.new(name="Lower")
    for vertex in volume.data.vertices:
        blend = max(0, min(1, (vertex.co.z - joint + .048) / .096))
        blend = blend * blend * (3 - 2 * blend)
        upper.add([vertex.index], 1 - blend, "REPLACE")
        lower.add([vertex.index], blend, "REPLACE")
    modifier = volume.modifiers.new("Deform skin with original joint controls", "ARMATURE")
    modifier.object = rig
    modifier.use_deform_preserve_volume = True
    return volume


def facial_sculpt(head, skin, bronze, pigment):
    width = .087 if bronze else .091
    jaw = .061 if bronze else .072
    skull = [
        (-.126, .042, .037, .033), (-.114, .074, jaw, .031),
        (-.094, .087, jaw * 1.08, .016), (-.067, .092, width * .85, .009),
        (-.043, .105, width * .91, .004), (-.028, .108, width * .94, .002),
        (-.015, .105, width * .97, .001), (-.004, .104, width, -.004),
        (.024, .100, width, -.009), (.049, .102, width * .96, -.015),
        (.088, .102, width * .90, -.012), (.117, .081, width * .76, -.014),
        (.141, .047, .049, -.018), (.147, .024, .024, -.018),
    ]
    rings = 80
    vertices = []
    for z, x_radius, y_radius, shift in skull:
        for i in range(rings):
            angle = tau * i / rings
            y = y_radius * sin(angle)
            x = x_radius * cos(angle) + shift
            if cos(angle) > 0:
                sockets = exp(-((abs(y) - .038) / .018)**2 - ((z - .023) / .024)**2)
                cheeks = exp(-((abs(y) - .060) / .022)**2 - ((z + .018) / .036)**2)
                lips = exp(-(y / .038)**2 - ((z + .071) / .013)**2)
                bridge = exp(-(y / .014)**2 - ((z - .018) / .049)**2)
                nose_width = .0115 if bronze else .015
                nose_tip = exp(-(y / nose_width)**2 - ((z + .023) / .019)**2)
                nose_wings = exp(-((abs(y) - nose_width) / .010)**2 - ((z + .035) / .009)**2)
                x += -.019 * sockets + .014 * cheeks + .016 * lips
                x += .017 * bridge + .040 * nose_tip + .015 * nose_wings
            vertices.append((x, y, z))
    faces = [tuple(reversed(range(rings)))]
    for j in range(len(skull) - 1):
        for i in range(rings):
            k = j * rings + i
            k_next = j * rings + (i + 1) % rings
            faces.append((k, k_next, k_next + rings, k + rings))
    faces.append(tuple(range(len(vertices) - rings, len(vertices))))
    face = mesh("Long oval face" if bronze else "Broad angular face", head, skin, vertices, faces)
    surface = face.modifiers.new("Sculpt smoothing", "SUBSURF")
    surface.levels = 2
    surface.render_levels = 2

    eyelid = material("Warm eyelid", (.28, .118, .068) if bronze else (.207, .079, .044), rough=.64)
    sclera = material("Shadowed sclera", (.44, .39, .32), rough=.31)
    iris = material("Amber iris" if bronze else "Gray iris",
                    (.113, .052, .017) if bronze else (.09, .12, .113), rough=.28)
    lip = material("Weathered lip", (.24, .083, .07) if bronze else (.19, .053, .049), rough=.62)
    shadow = material("Pupil and nostril", (.010, .006, .004), rough=.44)
    stroke("Closed mouth", head, pigment, ((.096, -.033, -.074), (.108, -.016, -.073), (.117, 0, -.071), (.108, .016, -.073), (.096, .033, -.074)), .0010)
    stroke("Lower lip", head, lip, ((.095, -.030, -.077), (.109, -.016, -.079), (.115, 0, -.079), (.109, .016, -.079), (.095, .030, -.077)), .0019)
    for sign in (-1, 1):
        orbit = .039 * sign
        oval(head, skin, (-.016, .085 * sign, -.007), (.018, .013, .033), (sign * .26, -.12, 0))
        oval(head, pigment, (.126, .012 * sign, -.037), (.0037, .0037, .0022), n=14)
        oval(head, sclera, (.074, orbit, .020), (.013, .016, .0078), n=24)
        oval(head, iris, (.0865, orbit, .021), (.0021, .0057, .0057), n=24)
        oval(head, shadow, (.0882, orbit, .021), (.0012, .0024, .0024), n=16)
        upper = [(.076, orbit - .017, .019), (.083, orbit - .009, .026),
                 (.087, orbit + .002, .028), (.082, orbit + .013, .023), (.075, orbit + .017, .018)]
        lower = [(x, y, .039 - z) for x, y, z in upper]
        stroke("Upper eyelid", head, eyelid, upper, .0017)
        stroke("Lower eyelid", head, skin, lower, .0020)
        stroke("Eyebrow", head, pigment, ((.095, orbit - .018, .039), (.100, orbit, .046), (.085, orbit + .018, .038)), .0027)
    scar = material("Healed scar", (.33, .12, .093), rough=.69)
    side = -1 if bronze else 1
    stroke("Healed cheek scar", head, scar, ((.088, side * .058, -.028), (.082, side * .064, -.048),
                                          (.071, side * .069, -.069)), .0015)


def visor(head, metal, trim, bronze):
    """Build the face guard with real openings and a separate brow rim."""
    rows, columns = 150, 190

    def surface(angle, z):
        front = .069 + (.108 + .008 * exp(-((z + .021) / .037)**2)) * cos(angle)
        lower_edge = .016 * abs(sin(angle)) * ((.055 - z) / .178)**3
        return front, .118 * sin(angle), z + lower_edge

    vertices = []
    for row in range(rows + 1):
        for column in range(columns + 1):
            vertices.append(surface(-1.14 + 2.28 * column / columns, -.123 + .178 * row / rows))

    holes = ((-.81, -.56, -.33, .33, .56, .81), (-.70, -.45, -.23, .23, .45, .70), (-.52, -.29, .29, .52))
    faces = []
    for row in range(rows):
        z = -.123 + .178 * (row + .5) / rows
        for column in range(columns):
            angle = -1.14 + 2.28 * (column + .5) / columns
            side = abs(angle)
            eye_slit = .18 < side < .64 and abs(z - (.022 + .006 * (side - .40))) < .0087
            breathing_hole = any(
                ((angle - center) / .078)**2 + ((z + .043 + .025 * level) / .009)**2 < 1
                for level, centers in enumerate(holes) for center in centers
            )
            if eye_slit or breathing_hole:
                continue
            idx = row * (columns + 1) + column
            faces.append((idx, idx + 1, idx + columns + 2, idx + columns + 1))
    guard = mesh("Perforated bronze face guard" if bronze else "Perforated iron face guard",
                 head, metal, vertices, faces)
    thickness = guard.modifiers.new("Face guard thickness", "SOLIDIFY")
    thickness.thickness = .004
    bevel = guard.modifiers.new("Wear on aperture rims", "BEVEL")
    bevel.width = .00055
    bevel.segments = 2

    liner = material("Dark padded visor lining", (.013, .008, .005), rough=.92)
    for side in (-1, 1):
        inset = [
            (x - .018, y * .94, z)
            for x, y, z in (surface(side * angle, height) for height in (-.111, .049)
                            for angle in (.63, .82, 1.03, 1.20))
        ]
        mesh("Dark lateral liner", head, liner, inset, [(i, i + 1, i + 5, i + 4) for i in range(3)])
    breath_liner = [(x - .022, y * .96, z) for x, y, z in
                    (surface(-1.07 + 2.14 * step / 20, height)
                     for height in (-.116, -.018) for step in range(21))]
    mesh("Dark padding behind breathing vents", head, liner, breath_liner,
         [(i, i + 1, i + 22, i + 21) for i in range(20)])

    stroke("Brow edge", head, trim, [surface(-1.14 + 2.28 * i / 12, .050) for i in range(13)], .0032)
    stroke("Jaw edge", head, trim, [surface(-1.14 + 2.28 * i / 12, -.122) for i in range(13)], .0028)
    stroke("Hammered nose ridge", head, trim, [surface(0, z) for z in (-.085, -.024, .022, .050)], .004)
    for sign in (-1, 1):
        for z in (.037, -.043, -.091):
            x, y, height = surface(sign * 1.07, z)
            oval(head, trim, (x + .003, y, height), (.005, .006, .006), n=12)


def helmet(head, metal, trim, leather, bronze):
    shape(head, metal, [(.042, .108, .104, -.017), (.059, .121, .106, -.015),
                        (.076, .109, .104, -.015), (.106, .09, .088, -.009),
                        (.146, .068, .064, -.012), (.17, .031, .03, -.014)])
    brim = band(head, trim, .044, .014, .151 if bronze else .126, .118)
    brim.location.x = -.008
    back = oval(head, metal, (-.076, 0, -.023), (.046, .111, .078), (0, -.4, 0))
    back.name = "Hammered nape guard"
    for sign in (-1, 1):
        cheek = oval(head, metal, (.014, sign * .085, -.049), (.081, .023, .065), (0, -.38, sign * .16))
        cheek.name = "Hinged cheek guard"
        oval(head, trim, (.031, sign * .107, -.004), (.009, .006, .009), n=14)
        stroke("Chin strap", head, leather, ((.026, sign * .071, -.041), (.047, sign * .069, -.095),
                                             (.096, sign * .028, -.117), (.104, 0, -.118)), .0047)
    visor(head, metal, trim, bronze)
    if bronze:
        crest = material("Dyed horsehair", (.19, .010, .006), rough=.85)
        relief(crest, noise(crest, 140, 2, "Horsehair grooves", (3, 4, .11)).outputs["Fac"], .001, .6)
        for i in range(37):
            t = -1.02 + i * 2.19 / 36
            oval(head, crest, (-.183 * sin(t) - .016, 0, .057 + .157 * cos(t)),
                 (.0094, .021 + .006 * sin(i * 3.1)**2, .050), (0, -t, 0), n=12)
        oval(head, metal, (-.035, 0, .151), (.132, .023, .039), (0, -.14, 0))
    else:
        oval(head, metal, (-.036, 0, .151), (.112, .026, .044), (0, -.18, 0))
        stroke("Raised iron ridge", head, trim, ((.072, 0, .164), (-.026, 0, .196), (-.133, 0, .169)), .0043)


def costume_motion(chest, bronze):
    for index, tab in enumerate(obj for obj in chest.children if obj.name.startswith("Pteruges")):
        tile = next(obj for obj in tab.children if obj.type == "MESH")
        length = abs(min(vertex.co.z for vertex in tile.data.vertices))
        cloth = tile.data.materials[0]
        if index % 2:
            bpy.data.objects.remove(tile, do_unlink=True)
            rows, columns = 12, 8
            vertices = []
            for row in range(rows + 1):
                u = row / rows
                for column in range(columns + 1):
                    v = column / columns * 2 - 1
                    width = .042 * (1 - .27 * u)
                    vertices.append((.009 + .037 * u**2 + sin(v * 8.5) * .007 * u,
                                     width * v, -length * u + .009 * v**2 * u**6))
            faces = []
            for row in range(rows):
                for column in range(columns):
                    point = row * (columns + 1) + column
                    faces.append((point, point + 1, point + columns + 2, point + columns + 1))
            folds = mesh("Woven skirt panel" if bronze else "Suede skirt panel", tab, cloth, vertices, faces)
            solid = folds.modifiers.new("Hem thickness", "SOLIDIFY")
            solid.thickness = .0024
            folds.shape_key_add(name="Rest folds")
            flex = folds.shape_key_add(name="Wind and leg motion")
            for point in flex.data:
                fraction = -point.co.z / length
                point.co.x += .048 * fraction**2
                point.co.y += sin(fraction * 4) * .006
            for frame in range(1, 193, 4):
                rest = .23 + .20 * sin(frame * .25 + index * 1.4)
                swing = .37 * exp(-((frame - 120) / 16)**2) + .28 * exp(-((frame - 160) / 11)**2)
                flex.value = max(0, min(1, rest + swing))
                flex.keyframe_insert("value", frame=frame)
        else:
            for frame in range(1, 193, 4):
                tab.rotation_euler.y = -.31 + .055 * sin(frame * .22 + index * 1.7)
                tab.keyframe_insert("rotation_euler", frame=frame)


def sandal(foot, skin, leather, bronze, side):
    for obj in tuple(foot.children):
        if obj.type == "MESH":
            bpy.data.objects.remove(obj, do_unlink=True)
    footbed = oval(foot, leather, (.045, 0, -.066), (.147, .062, .013))
    footbed.name = "Leather sandal sole"
    oval(foot, skin, (.031, 0, -.026), (.105, .042, .027))
    oval(foot, skin, (.112, -side * .004, -.039), (.053, .049, .019))
    nail = material("Dusty toenail", (.42, .237, .155) if bronze else (.30, .144, .087), rough=.57)
    for index in range(5):
        y = side * (-.033 + .018 * index)
        x = .16 - .009 * index
        size = .016 - .002 * index
        toe = oval(foot, skin, (x, y, -.043), (.023 - index * .0024, size * .72, .014), n=16)
        toe.name = "Toes"
        oval(foot, nail, (x+.011, y, -.030), (.008, size * .49, .0014), n=12)
    for x, height in ((.016, .008), (.084, -.010), (.119, -.022)):
        stroke("Sandal strap", foot, leather,
               ((x, -.054, -.055), (x, -.037, height-.015), (x, 0, height),
                (x, .037, height-.015), (x, .054, -.055)), .0052)


def gear(base, bronze):
    chest, head, limbs = maquette(base, bronze)
    age_costume(base)
    materials = {mat for obj in base.children_recursive if obj.type == "MESH" for mat in obj.data.materials}
    metal = next(mat for mat in materials if mat.name.startswith(("Hammered bronze", "Blued iron")))
    trim = next(mat for mat in materials if mat.name.startswith("Burnished rim"))
    leather = next(mat for mat in materials if mat.name.startswith("Leather"))
    skin = skin_surface(bronze)
    pigment = material("Dark stubble and brow", (.046, .022, .017) if bronze else (.032, .022, .017), rough=.84)

    for obj in tuple(head.children):
        bpy.data.objects.remove(obj, do_unlink=True)
    facial_sculpt(head, skin, bronze, pigment)
    helmet(head, metal, trim, leather, bronze)

    for side, (thigh, calf, foot, arm, wrist, palm) in limbs.items():
        for segment in (thigh, calf, arm, wrist):
            for obj in tuple(segment.children):
                if obj.type == "MESH" and obj.data.materials[0].name.startswith("Skin"):
                    bpy.data.objects.remove(obj, do_unlink=True)
        for obj in palm.children:
            if obj.type == "MESH" and obj.data.materials[0].name.startswith("Skin"):
                obj.data.materials[0] = skin

        sandal(foot, skin, leather, bronze, side)

        armour_side = "left" if side == 1 else "right"
        deformable_skin(base, f"{armour_side} arm", skin, (arm, wrist), (.319, .312), [
            (-.079, .032, .034), (-.053, .071, .079), (.009, .093, .099),
            (.055, .096, .095, .005), (.099, .087, .083, .016), (.146, .099, .077, .012),
            (.208, .084, .072, .008), (.259, .061, .061, -.006), (.285, .05, .051, -.006),
            (.304, .052, .052, -.006), (.323, .052, .051, -.004), (.345, .056, .054, .002),
            (.373, .070, .062, .007), (.420, .066, .059), (.484, .057, .05),
            (.557, .043, .039), (.619, .036, .037), (.638, .032, .034),
        ])
        deformable_skin(base, f"{armour_side} leg", skin, (thigh, calf), (.430, .430), [
            (-.087, .072, .077), (-.019, .096, .097), (.056, .118, .097, .015),
            (.143, .119, .100, .02), (.231, .103, .091, .019), (.303, .089, .081, .016),
            (.369, .078, .070, .006), (.399, .067, .066), (.429, .069, .067, .012),
            (.451, .060, .063, .004), (.477, .062, .065, -.011), (.518, .078, .072, -.016),
            (.578, .081, .075, -.012), (.657, .065, .058, -.005), (.739, .046, .052),
            (.810, .040, .046), (.860, .044, .045),
        ])
        for height, radius in ((.102, .092), (.314, .069)):
            band(calf, leather, height, .021, radius, radius * .95)
            oval(calf, trim, (.013, radius*.96 * side, height+.011), (.011, .004, .009), n=12)

    for obj in chest.children:
        if obj.type == "MESH" and obj.data.materials[0].name.startswith("Skin"):
            obj.data.materials[0] = skin
    costume_motion(chest, bronze)
    return chest, head, limbs
