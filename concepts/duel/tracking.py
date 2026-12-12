"""Two camera studies, both measured against the same one-based frame clock."""
import bpy
from mathutils import Vector
from actors import pose
import numpy as np

def sample(f,keys):
    for i, (a,b) in enumerate(zip(keys,keys[1:])):
        if f<=b[0]:
            p,q=keys[max(0,i-1)],keys[min(i+2,len(keys)-1)]
            dt=b[0]-a[0]
            t=(f-a[0])/dt
            u=np.array(a[1:])
            v=np.array(b[1:])
            m=(v-np.array(p[1:]))*(dt/(b[0]-p[0]))
            n=(np.array(q[1:])-u)*(dt/(q[0]-a[0]))
            return u+(v-u)*t*t*(3-2*t)+m*t*(1-t)**2-n*t*t*(1-t)

def track(wide=False):
    cam = bpy.context.scene.camera
    cam.data.lens = 31 if wide else 41
    cam.data.dof.aperture_fstop = 4 if wide else 1.4
    # camera x, y, height, point of interest x and height
    intimate = [(1,2.25,-5.85,1.3,0,1.03),(49,1.04,-5.26,.94,-.02,1.04),
                (66,.7,-5.48,.9,0,1.137),(82,.34,-4.88,.8,.03,1.03),
                (109,-.13,-4.78,.74,-.08,.96),(133,-.83,-4.54,.59,-.399,.965),
                (161,-1.7,-4.91,.37,-.61,.91),(192,-2.14,-4.46,.28,-.58,.92)]
    expansive = [(1,3.98,-5.83,.24,0,1.85),(82,2.03,-5.11,.18,.04,1.55),
                 (130,.95,-4.85,.21,-.37,1.45),(192,-.69,-4.49,.22,-.57,1.31)]
    for f in range(1,193):
        x,y,z,c,h=sample(f,expansive if wide else intimate)
        loc=Vector((x,y,z))
        pose(cam,f,loc,(Vector((c,0,h))-loc).to_track_quat('-Z','Y').to_euler())
        cam.data.dof.focus_distance=(Vector((c,0,1))-loc).length
        cam.data.dof.keyframe_insert('focus_distance',frame=f)
    bpy.context.scene.frame_set(28)
