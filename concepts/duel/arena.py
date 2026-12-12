"""Original amphitheatre study. Blender, metric units, ring center on the action."""
import bpy
import math
import random
from math import sin, cos, pi, tau
from mathutils import Vector

def material(name, color, metal=0, rough=.65, grain=0, scale=12):
    mat = bpy.data.materials.new(name)
    mat.diffuse_color = (*color, 1)
    mat.use_nodes = True
    tree = mat.node_tree
    bs = tree.nodes.get("Principled BSDF")
    bs.inputs['Base Color'].default_value = (*color, 1)
    bs.inputs['Metallic'].default_value = metal
    bs.inputs['Roughness'].default_value = rough
    if grain:
        def node(kind, x, y):
            n = tree.nodes.new("ShaderNode"+kind)
            n.location = (x, y)
            return n
        tex = node("TexCoord", -1150, 0)
        noise = node("TexNoise", -930, 0)
        tree.links.new(tex.outputs['Object'], noise.inputs[0])
        noise.inputs['Scale'].default_value = scale
        noise.inputs['Detail'].default_value = 5
        noise.inputs['Roughness'].default_value = .7
        ramp = node("ValToRGB", -630, 150)
        for e, v, t in zip(ramp.color_ramp.elements, ((.72,1.22) if name in ("Skin","Hammered bronze","Blued iron","Leather","Travertine") else (.42,1.35)), (.25,.74)):
            e.position = t
            e.color = (*(c*v for c in color),1)
        tree.links.new(noise.outputs[0], ramp.inputs[0])
        tree.links.new(ramp.outputs[0], bs.inputs['Base Color'])
        bump = node("Bump", -320, -150)
        bump.inputs['Strength'].default_value = .46
        bump.inputs['Distance'].default_value = grain
        tree.links.new(noise.outputs[0], bump.inputs['Height'])
        tree.links.new(bump.outputs[0], bs.inputs['Normal'])
    return mat

class Batch:
    def __init__(self):
        self.v, self.f = [], []
    def bridge(self, rows, caps=True):
        count = len(rows[0])
        if caps:
            self.f.append(tuple(range(len(self.v),len(self.v)+count))[::-1])
        for i,row in enumerate(rows):
            k = len(self.v)
            if i:
                for j in range(count):
                    a,b = k+j, k+(j+1)%count
                    self.f.append((a-count,b-count,b,a))
            self.v.extend(row)
        if caps:
            self.f.append(tuple(range(k,k+count)))
    def obj(self,name,mat):
        m = bpy.data.meshes.new(name)
        m.from_pydata(self.v,[],self.f)
        m.materials.append(mat)
        o = bpy.data.objects.new(name,m)
        bpy.context.collection.objects.link(o)
        return o

def arena():
    rng = random.Random(72)
    r = rng.uniform
    stone = [material("Travertine", (v,v*.78,v*.55), grain=.035,scale=3) for v in (.58,.46,.39)]
    red = material("Madder lake",(.36,.021,.008))
    gold = material("Ochre", (.7,.38,.095))
    wood = material("Cedar", (.11,.049,.022))
    canvas = material("Linen", (.83,.64,.41))
    pale = material("Dust", (.52,.305,.125),grain=.009,scale=52)
    batches = {}
    def batch(mat):
        if mat not in batches:
            batches[mat] = Batch()
        return batches[mat]
    def xyz(a,d,h):
        return (sin(a)*d,cos(a)*d,h)
    def block(mat,a,b,d,e,h,z):
        batch(mat).bridge([[xyz(x,y,t) for x,y in [(a,d),(b,d),(b,e),(a,e)]] for t in (h,z)])
    def ring(mat,d,e,h,z,n=120):
        for i in range(n):
            block(mat,tau*i/n,tau*(i+1)/n,d,e,h,z)
    bpy.ops.mesh.primitive_plane_add(size=72, location=(0,0,-.002))
    ground = bpy.context.object
    ground.name = "Raked sand"
    ground.data.materials.append(pale)
    # Chips of limestone and grit concentrated in the foreground.
    for i in range(6800):
        x,y = r(-6,6), r(-4,6)
        k = .0015+.016*rng.random()**4
        batch(rng.choice([pale,*stone])).bridge([[(x+k*cos(t)*s,y+.65*k*sin(t)*s,z) for t in (0,1.5,3.3,4.7)] for s,z in [(1,-.002),(.52,k*r(.1,.65))]])
    ring(stone[1],15,16,-.1,2.4)
    for h in (.18,1.94,2.27,2.43):
        ring(stone[0],14.83,16,h,h+.115)
    for i in range(80):
        a = i*tau/80
        block(stone[2],a-.004,a+.004,14.95,15,.2,1.94)
    # Tiers and a crowd of seated figures with tunics, hair and faces.
    tunics = [material("Tunic",c) for c in [(.51,.32,.17),(.63,.53,.42),(.24,.09,.04),(.13,.135,.12),(.25,.15,.082),(.32,.23,.17)]]
    skin = [material("Spectator",c) for c in [(.39,.19,.09),(.22,.083,.045),(.52,.28,.16)]]
    def form(mat,a,d,rows):
        batch(mat).bridge([[xyz(a+cos(t*tau/6)*w/d,d+sin(t*tau/6)*w*.73,z) for t in range(6)] for w,z in rows])
    for j in range(14):
        d,h = 16+j*.81,2.45+j*.54
        ring(stone[1],d,d+.84,h-.56,h)
        for i in range(int(tau*d/.57)):
            a = i*.57/d+r(-.06,.06)/d
            if abs(a) > 1.65 and a<tau-1.6: continue
            if (a*20/tau)%1 < .10 or rng.random()<.05: continue
            q = d+r(.18,.42)
            z = h+r(.68,.92)
            form(rng.choice(tunics),a,q,[(.22,h-.07),(.26,z-.14),(.115,z)])
            form(rng.choice(skin),a,q-.035,[(.079,z-.035),(.122,z+.127),(.083,z+.215)])
            form(wood,a,q-.023,[(.128,z+.116),(.088,z+.227)])
    # Arcades with recessed spandrels, wedge stones, piers and cornices.
    for level in range(2):
        d,h = 27.5+level*.38,9.43+level*5.25
        for i in range(36):
            a = i*tau/36
            step = pi/36
            block(stone[1],a-step,a+step,d,d+2,h+4.32,h+5.25)
            block(stone[1],a-step,a-1.52/d,d,d+2,h,h+4.4)
            block(stone[1],a+1.52/d,a+step,d,d+2,h,h+4.4)
            block(stone[0],a-step-.013,a-step+.013,d-.42,d,h,h+4.51)
            for k in (0,.26,4.10,4.43):
                block(stone[0],a-step-.021,a-step+.021,d-.56,d,h+k,h+k+.19)
            for j in range(15):
                u,v = pi*j/15,pi*(j+1)/15
                for l,m in [(1.52,1.91),(1.91,None)]:
                    def arc(t,s,y):
                        return xyz(a+cos(t)*(s or 1.91)/d,y,h+2.49+(s*sin(t) if s else 1.93))
                    batch(rng.choice(stone)).bridge([[arc(u,l,y),arc(v,l,y),arc(v,m,y),arc(u,m,y)] for y in (d-(.17 if m else 0),d+2)])
        for k in (4.72,5.08):
            ring(stone[0],d-.5,d+2,h+k,h+k+.17)
    for i in range(36):
        a = i*tau/36
        block(wood,a-.003,a+.003,27.3,27.5,19,23.5)
        if i%7 not in (0,1):
            for j in range(8):
                t = a+j*tau/288
                b = t+tau/288
                z = 22.8-.58*sin(pi*j/8)
                f = 22.8-.58*sin(pi*(j+1)/8)
                batch(canvas).bridge([[xyz(t,d,z+k),xyz(b,d,f+k),xyz(b,d,f+k+.028),xyz(t,d,z+k+.028)] for d,k in [(27.5,0),(22,-1.7),(18,-2.16)]])
    for i in range(20):
        a = tau*i/20
        block(wood,a-.004,a+.004,15,15.14,2.4,6.94)
        block(gold,a-.038,a+.038,14.82,14.91,6.7,6.78)
        for j in range(15):
            t = a-.033+j*.0044
            d = 14.72+.05*cos(1.3*j)
            block(gold if j in (1,13) else red,t,t+.0046,d,d+.088,3.6+.24*abs(j-7)/7,6.7)
            if abs(j-7)<5:
                block(gold,t,t+.0046,d-.035,d,.08*abs(j-7)+4.76,5.59-.08*abs(j-7))
    for mat,b in batches.items():
        b.obj(mat.name,mat)

def daylight():
    scene = bpy.context.scene
    scene.render.engine = 'CYCLES'
    scene.cycles.samples = 4
    scene.cycles.use_denoising = True
    scene.cycles.max_bounces = 3
    scene.cycles.diffuse_bounces = 1
    scene.cycles.sample_clamp_indirect = 4
    scene.view_settings.look = 'AgX - Medium High Contrast'
    scene.world.use_nodes = True
    bg = scene.world.node_tree.nodes.get('Background')
    bg.inputs[0].default_value = (.58,.71,.95,1)
    bg.inputs[1].default_value = .52
    bpy.ops.object.light_add(type='SUN', location=(-6,4,8))
    sun = bpy.context.object
    sun.name = "Late afternoon"
    sun.data.energy = 8.7
    sun.data.color = (1,.71,.42)
    sun.data.angle = .055
    sun.rotation_euler = Vector((.9,-.47,-1.02)).to_track_quat('-Z','Y').to_euler()
    bpy.ops.object.camera_add(location=(1.56,-5.65,.62))
    cam = scene.camera = bpy.context.object
    cam.data.lens = 47
    cam.rotation_euler = (Vector((0,0,.98))-cam.location).to_track_quat('-Z','Y').to_euler()
    cam.data.dof.use_dof = True
    cam.data.dof.focus_distance = cam.location.xy.length
    cam.data.dof.aperture_fstop = 1.15
    scene.render.resolution_x, scene.render.resolution_y = 960,540
    scene.render.resolution_percentage = 100
    scene.render.fps = 24
    scene.frame_end = 192
