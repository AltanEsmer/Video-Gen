"""Small ballistic grains mark the knee cue in the animatic."""
import bpy
import random
from math import cos, sin, tau
from arena import material
from actors import oval

def grains(knee):
    randomizer = random.Random(34)
    r = randomizer.uniform
    dust = material("Airborne sand",(.67,.411,.167))
    for j in range(96):
        a = r(0,tau)
        speed = r(.47,1.58)
        t0 = knee + randomizer.randint(0,3)
        v = r(.49,2.1)
        radius = r(.0015,.0085)
        p = oval(None,dust,(0,0,0),(radius,radius,radius*.7),n=5)
        for i in range(-1,15):
            t = i/24
            z = v*t-4.905*t*t
            p.location = (-1.418 + cos(a)*(.055+speed*t),-.14+sin(a)*(.06+speed*t),max(-.025,z))
            p.keyframe_insert('location',frame=t0+i)
