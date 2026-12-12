"""Refine the approved blocking on a fixed-length joint rig."""
from math import sin, cos, pi, sqrt
from mathutils import Vector as V
import bpy
from actors import pose, reach, sample, step
from animatic_clock import base_frame


def weight(f, a, peak, b):
    return sample(f,[(a,0),(peak,1),(b,0)])[0]


def marks(bronze):
    if bronze:
        return [[(1,-1.72),(11,-1.72),(24,-1.225),(114,-1.225),(126,-1.506),
                 (135,-1.506),(148,-1.818)],
                [(1,-1.21),(32,-1.21),(44,-.783),(54,-.783),(66,-.583),
                 (120,-.583),(136,-1.02)]]
    return [[(1,-1.626),(20,-1.626),(33,-1.197),(77,-1.197),(84,-1.245),
             (99,-1.245),(118,-.608),(130,-.608),(142,-.414)],
            [(1,-1.186),(3,-1.186),(14,-.793),(96,-.793),(108,-.343),
             (116,-.343),(126,.033)]]


def plant(side, f, steps, bronze):
    x, lift = step(f, steps)
    tilt = 0
    for (a,start),(b,end) in zip(steps,steps[1:]):
        if a < f < b and start!=end:
            t = (f-a)/(b-a)
            tilt = .24*sin(t*2*pi)*(1 if end>start else -1)
    if bronze and side==-1:
        t = sample(f,[(147,0),(160,1)])[0]
        tilt += 1.14*t
    # Roll the sole around the ground and flatten at each planted frame.
    h = .064*cos(tilt)+.041*sin(tilt)+sqrt((.151*sin(tilt))**2+(.017*cos(tilt))**2)
    return V((x,side*.157,h-.002+lift*.79)),tilt


def refine(cues):
    scene = bpy.context.scene
    for bronze in (True,False):
        root=scene.objects['Bronze' if bronze else 'Iron']
        def parts(name):
            return sorted([o for o in root.children if o.name.split('.')[0]==name],key=lambda o:o.name)
        chest,=parts('Thorax')
        head=next(o for o in chest.children if o.name.startswith('Helmet and face'))
        arms=list(zip(parts("Upper arm"),parts("Forearm"),parts("Hand")))
        legs=list(zip(parts("Thigh"),parts("Calf"),parts("Sandal")))
        steps=marks(bronze)
        for frame in range(1,193):
            scene.frame_set(frame)
            f=base_frame(frame,cues)
            hip=chest.location.copy()
            pivot=chest.rotation_euler.copy()
            feet=[plant(side,f,steps[i],bronze) for i,side in enumerate((-1,1))]
            old_z=hip.z
            # Keep each ankle within reach of the pelvis throughout a stride.
            for ankle,_ in feet:
                dx=hip.x-ankle.x
                ceiling=ankle.z+sqrt(max(.01,.857**2-dx**2-.065**2))
                hip.z=(hip.z+ceiling-sqrt((hip.z-ceiling)**2+.00026))*.5
            if bronze:
                hip.z+=.018*sample(f,[(148,0),(160,1),(169,.56),(180,.95),(192,.47)])[0]
                hip.z-=sample(f,[(152,0),(160,.014),(170,.018),(185,.018),(192,.016)])[0]
            else:
                pivot.y+=.028*sin((f-136)*.32)*sample(f,[(126,0),(146,1)])[0]
            hip.y=.021*sin(.179*f)*weight(f,0,24,54)
            pose(chest,frame,hip,pivot)
            gaze=head.rotation_euler.copy()
            gaze.y+=.027*sin(.278*f)+(.17*weight(f,149,175,214) if not bronze else .08*weight(f,156,169,193))
            gaze.z+=.027*sin(.19*f)
            pose(head,frame,head.location.copy(),gaze)
            for i,side in enumerate((-1,1)):
                thigh,calf,foot=legs[i]
                ankle,roll=feet[i]
                pose(foot,frame,ankle,(0,roll,side*.13))
                down=max(0,min(1,(f-147)/13)) if bronze and side==-1 else 0
                reach(frame,thigh,calf,hip+V((0,side*.104,0)),ankle,V((1,side*.16,-down*.85)),.43)
                arm,wrist,palm=arms[i]
                shoulder=hip+pivot.to_matrix()@V((0,side*.213,.48))
                hand=palm.location.copy()
                hand.z+=hip.z-old_z
                angle=palm.rotation_euler.copy()
                if bronze and i==0:
                    hand.x-=.222*weight(f,70,76,82)
                    hand.y-=.036*weight(f,70,76,82)
                    hand.y-=.087*weight(f,102,121,145)
                if bronze and i==1:
                    shift=weight(f,101,116,132)
                    hand.y+=.21*shift
                    hand.x-=.185*shift
                    angle.z+=.70*shift
                if not bronze and i==1:
                    hand.x-=.079*weight(f,107,116,124)
                if not bronze and i==0:
                    hand.y-=.08*weight(f,97,131,208)
                # Clear contact-surface interpenetration without visible separation.
                if bronze and i==0 and frame==cues["clash"]:
                    hand.x-=.003
                if not bronze and i==1 and frame==cues["bash"]:
                    hand.x-=.003
                d=hand-shoulder
                if d.length>.635:
                    hand=shoulder+d.normalized()*.635
                pose(palm,frame,hand,angle)
                reach(frame,arm,wrist,shoulder,hand,V((-.66,side*.48,-1)),.319)
    scene.frame_set(1)
