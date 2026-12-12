"""Original jointed maquettes for the two performers. Local +X faces the other actor."""
import bpy
import math
from math import sin, cos, pi, tau, sqrt
from mathutils import Vector as V, Euler
from arena import Batch, material

def parent(name, base, at=(0,0,0)):
    o = bpy.data.objects.new(name, None)
    bpy.context.collection.objects.link(o)
    o.empty_display_size = .035
    o.parent, o.location = base, at
    return o

def shape(base, mat, rows, at=(0,0,0), rot=(0,0,0), n=24, smooth=True):
    # Rings are (height, forward radius, transverse radius, optional offset).
    b = Batch()
    b.bridge([[(x*cos(i*tau/n)+(shift[0] if shift else 0),y*sin(i*tau/n),z)
               for i in range(n)] for z,x,y,*shift in rows])
    o = b.obj(mat.name,mat)
    o.parent, o.location, o.rotation_euler = base,at,rot
    if smooth:
        for p in o.data.polygons[:-1]:
            if len(p.vertices)==4: p.use_smooth=True
    return o

def oval(base,m,at,size,rot=(0,0,0),n=20):
    x,y,z = size
    return shape(base,m,[(z*sin(t),x*cos(t),y*cos(t)) for t in
                 [i*pi/12 for i in range(-6,7)]],at,rot,n)

def band(base,m,z,h,x,y,at=(0,0,0),rot=(0,0,0)):
    return shape(base,m,[(z,x*.96,y*.96),(z+.002,x,y),(z+h-.002,x,y),
                         (z+h,x*.96,y*.96)],at,rot)

def gear(base,bronze):
    metal = material("Hammered bronze" if bronze else "Blued iron",
                     (.52,.26,.073) if bronze else (.23,.255,.28),.85,.32,.0016,45)
    trim = material("Burnished rim",(.81,.46,.13) if bronze else (.51,.54,.56),.83,.24)
    cloth = material("Oxide red" if bronze else "Chestnut",(.37,.009,.006) if bronze else (.14,.05,.019),0,.8,.002,78)
    hide = material("Leather",(.077,.024,.009),.05,.51,.002,55)
    dark = material("Recess",(.014,.007,.004))
    skin = material("Skin",(.44,.178,.081) if bronze else (.31,.112,.053),0,.41,.0006,92)
    steel = material("Polished steel",(.64,.69,.74),.87,.2)
    chest = parent('Thorax',base)
    shape(chest,skin,[(-.095,.116,.14),(0,.148,.176),(.17,.117,.15),(.32,.147,.207),(.45,.158,.246),(.53,.11,.21),(.598,.085,.10),(.72,.082,.08)])
    # Cuirass and nested tassets.
    shape(chest,metal,[(.07,.145,.182),(.185,.134,.17),(.33,.16,.215),(.445,.178,.243),(.51,.145,.231),(.557,.11,.18),(.581,.087,.123)])
    for sign in (-1,1):
        oval(chest,metal,(.115,.096*sign,.44),(.076,.124,.088),(sign*.1,0,0))
        for j in range(3):
            oval(chest,metal,(.126,.044*sign,.34-.069*j),(.04,.053,.044))
        oval(chest,hide,(.004,.166*sign,.53),(.13,.04,.063),(0,-.17,0))
        for j in range(3):
            oval(chest,trim,(.12,.166*sign,.53-.018*j),(.006,.007,.007),n=8)
    band(chest,cloth,.016,.105,.17,.201)
    band(chest,hide,.037,.062,.18,.208)
    for k in (.036,.096): band(chest,trim,k,.009,.181,.209)
    for i in range(20):
        a = i*tau/20
        tab = parent('Pteruges',chest,(.153*cos(a),.18*sin(a),.041))
        tab.rotation_euler = (0,-.28,a)
        length = .22+.038*cos(2*a)+.014*sin(i*7)
        shape(tab,cloth if i%2 else hide,[(-length,.007,.028),(-length+.02,.011,.049),(.014,.013,.044)],n=8)
        oval(tab,trim,(.011,0,-length+.029),(.006,.009,.009),n=8)
        oval(chest,trim,(.18*cos(a),.209*sin(a),.071),(.007,.007,.007),n=8)
    band(chest,cloth,.57,.047,.107,.116)
    head = parent('Helmet and face',chest,(.01,0,.733))
    oval(head,skin,(0,0,.016),(.113,.094,.145))
    oval(head,dark,(.052,0,-.052),(.079,.092,.084))
    oval(head,skin,(.093,0,-.034),(.043,.069,.061))
    oval(head,skin,(.114,0,-.012),(.028,.021,.047),(0,-.24,0))
    oval(head,dark,(.134,0,-.058),(.004,.036,.006))
    for sign in (-1,1):
        oval(head,dark,(.105,.043*sign,.025),(.011,.026,.008))
        oval(head,skin,(.099,.044*sign,.041),(.02,.04,.01),(.16*sign,0,0))
        oval(head,metal,(.054,sign*.091,-.021),(.077,.019,.106),(0,-.32,-sign*.27))
        oval(head,trim,(.057,sign*.113,.014),(.015,.006,.015))
    shape(head,metal,[(-.073,.121,.113,-.043),(.022,.137,.126,-.015),(.09,.134,.124),(.152,.091,.092),(.17,.048,.045)])
    # Open eye line below the heavy brow.
    oval(head,dark,(.092,0,.007),(.066,.113,.055))
    oval(head,metal,(.091,0,-.064),(.071,.109,.066))
    for sign in (-1,1):
        for j in range(3):
            for k in range(4):
                a = sign*(.21+k*.217)
                oval(head,dark,(.091+.071*cos(a),.109*sin(a),-.046-.019*j),(.006,.006,.008),n=8)
    oval(head,trim,(.157,0,-.013),(.013,.012,.066))
    band(head,trim,.04,.012,.179,.153)
    shape(head,metal,[(.048,.191,.161),(.067,.153,.136),(.085,.133,.125)])
    if bronze:
        for j in range(25):
            a = -.99+2.32*j/24
            oval(head,cloth,(-.226*sin(a),0,.056+.226*cos(a)),(.02,.031,.083),(0,-a,0),12)
        oval(head,metal,(-.031,0,.147),(.171,.034,.067),(0,-.17,0))
    else:
        oval(head,metal,(-.037,0,.124),(.145,.044,.099),(0,-.16,0))
        oval(head,trim,(-.038,0,.139),(.143,.013,.089),(0,-.16,0))
    limbs = {}
    for side in (-1,1):
        thigh,calf,foot,arm,wrist,palm = [parent(n,base) for n in ('Thigh','Calf','Sandal','Upper arm','Forearm','Hand')]
        limbs[side]=(thigh,calf,foot,arm,wrist,palm)
        shape(thigh,skin,[(-.052,.065,.074),(.04,.116,.107),(.17,.115,.096),(.31,.091,.078),(.432,.07,.07)])
        oval(calf,skin,(0,0,0),(.074,.073,.08))
        shape(calf,skin,[(0,.066,.069),(.14,.084,.075),(.32,.05,.046),(.425,.042,.049)])
        shape(calf,metal,[(.055,.084,.082),(.14,.091,.084),(.345,.061,.059),(.383,.056,.055)])
        for k,r in [(.047,.085),(.105,.092),(.317,.068),(.374,.057)]:
            band(calf,trim if k in (.047,.374) else hide,k,.015,r,r)
        oval(foot,hide,(.044,0,-.021),(.139,.061,.056))
        oval(foot,hide,(.041,0,-.064),(.151,.067,.017))
        for j in range(3):
            oval(foot,cloth,(.112-.045*j,0,-.012+.012*j),(.015,.063,.042))
        oval(arm,skin,(0,0,.056),(.109,.103,.124))
        shape(arm,skin,[(0,.086,.084),(.111,.089,.092),(.192,.081,.084),(.268,.058,.059),(.32,.052,.054)])
        oval(arm,skin,(.038,0,.167),(.063,.069,.117))
        if side==1 or not bronze:
            for j in range(3):
                oval(arm,metal,(0,0,.054*j),(.123-j*.007,.124-j*.007,.093-j*.008))
                band(arm,trim,.03+.057*j,.01,.119-.007*j,.119-.007*j)
        band(arm,cloth,.19,.047,.093,.092)
        oval(wrist,skin,(0,0,.035),(.064,.061,.083))
        shape(wrist,skin,[(0,.056,.058),(.07,.073,.069),(.247,.043,.041),(.309,.041,.039)])
        shape(wrist,hide,[(.077,.076,.073),(.265,.051,.05)])
        for j in range(5):
            band(wrist,metal if j%2 else trim,.078+.04*j,.023,.079-.006*j,.076-.006*j)
        oval(palm,hide,(0,0,0),(.068,.055,.064))
        for j in range(4):
            oval(palm,skin,(.027,-.016,-.038+.024*j),(.049,.041,.014))
    prop = limbs[-1][-1]
    band(prop,hide,-.113,.22,.022,.022)
    oval(prop,trim,(0,0,-.104),(.041,.041,.041))
    oval(prop,trim,(0,0,.089),(.043,.111,.025))
    shape(prop,steel,[(.09,.011,.041),(.43,.008,.032),(.61,.006,.037),(.747,.001,.001)],n=4,smooth=False)
    shield = limbs[1][-1]
    radius=.311 if bronze else .432
    for m,x,r,h in [(hide,.005,radius,.06),(trim,.06,radius,.022),(metal,.075,radius-.026,.023),(cloth,.093,radius-.047,.015),(metal,.1,radius*.45,.022)]:
        band(shield,m,x,h,r,r,rot=(0,pi/2,0))
    oval(shield,trim,(.12,0,0),(.086,.126,.126))
    for i in range(24):
        a = i*tau/24
        oval(shield,trim,(.108,(radius-.058)*cos(a),(radius-.058)*sin(a)),(.009,.009,.009),n=8)
        if i%2==0:
            shape(shield,trim,[(-.075,.006,.023),(.071,.003,.003)],(.11,radius*.61*sin(a),radius*.61*cos(a)),(-a,0,0),n=4)
    return chest,head,limbs

def sample(f,keys):
    for (a,*u),(b,*v) in zip(keys,keys[1:]):
        if f<=b:
            t=max(0,(f-a)/(b-a))
            t=t*t*(3-2*t)
            return [x+t*(y-x) for x,y in zip(u,v)]
    return list(keys[-1][1:])

def pose(obj,f,location,angles):
    obj.location = location
    obj.rotation_euler = angles
    obj.keyframe_insert('location',frame=f)
    obj.keyframe_insert('rotation_euler',frame=f)

def reach(f,proximal,distal,start,end,pole,length):
    delta=end-start
    axis=delta.normalized()
    bend=(pole-axis*axis.dot(pole)).normalized()
    joint=(start+end)*.5+bend*sqrt(max(.0002,length**2-delta.length_squared*.25))
    for obj,a,b in [(proximal,start,joint),(distal,joint,end)]:
        obj.location=a
        obj.rotation_mode='QUATERNION'
        rot=(b-a).to_track_quat('Z','Y')
        if rot.dot(obj.rotation_quaternion)<0: rot.negate()
        obj.rotation_quaternion=rot
        obj.scale.z=(b-a).length/length
        for path in ('location','rotation_quaternion','scale'):
            obj.keyframe_insert(path,frame=f)

def step(f,keys):
    x,=sample(f,keys)
    for (a,u),(b,v) in zip(keys,keys[1:]):
        if a<f<b and u!=v:
            return x,.064*sin(pi*(f-a)/(b-a))
    return x,0

def cast(clash=76,bash=116,knee=160):
    for bronze in (True,False):
        base = parent('Bronze' if bronze else 'Iron',None)
        base.rotation_euler.z = 0 if bronze else pi
        chest,head,limbs = gear(base,bronze)
        if bronze:
            path=[(1,-1.47,.868,.14),(13,-1.38,.83,.18),(24,-1.22,.873,.12),(33,-1.13,.824,.19),(45,-1,.87,.13),(54,-1.06,.81,.04),(65,-1.01,.883,-.1),(76,-.77,.794,.28),(82,-.79,.799,.23),(96,-.85,.827,.14),(110,-.82,.794,.18),(116,-.78,.82,.16),(121,-.89,.88,-.28),(131,-1.14,.783,-.18),(140,-1.25,.84,.12),(150,-1.32,.725,.25),(160,-1.31,.474,.46),(169,-1.31,.479,.57),(192,-1.31,.48,.4)]
            feet={-1:[(1,-1.74),(11,-1.74),(24,-1.37),(114,-1.37),(126,-1.69),(135,-1.69),(148,-1.827)],
                  1:[(1,-1.2),(32,-1.2),(44,-.805),(54,-.805),(66,-.41),(124,-.41),(136,-1.02)]}
            hands=[(1,.39,1.17,.73),(30,.41,1.22,.54),(48,.36,1.28,.44),(59,.12,1.66,-.46),(66,-.105,1.87,-1.11),(71,.34,1.83,.07),(76,.66,1.34,1.29),(81,.56,1.38,.83),(94,.33,1.24,.5),(114,.09,.97,2.38),(124,-.17,1.05,2.38),(143,.24,.99,2.43),(160,.528,.61,2.31),(171,.51,.562,2.36),(192,.53,.61,2.33)]
            guard=[(1,.48,1.22,.09),(48,.5,1.28,-.04),(66,.41,1.18,.18),(76,.31,1.1,.28),(96,.45,1.19,.1),(116,.27,.87,.49),(127,.21,1,.53),(160,.49,.59,.56),(192,.42,.675,.53)]
        else:
            path=[(1,-1.42,.84,.18),(14,-1.23,.86,.12),(24,-1.11,.82,.14),(33,-.94,.855,.17),(50,-.909,.82,.13),(66,-.86,.8,.2),(76,-.88,.815,.18),(80,-.98,.792,-.08),(86,-1.04,.818,.01),(96,-.94,.8,.19),(108,-.7,.779,.22),(116,-.33,.783,.32),(125,-.29,.825,.21),(139,-.24,.859,.16),(152,-.23,.895,.067),(192,-.22,.903,.046)]
            feet={-1:[(1,-1.68),(20,-1.68),(33,-1.21),(77,-1.21),(84,-1.34),(105,-1.34),(118,-.624),(130,-.624),(142,-.414)],
                  1:[(1,-1.18),(3,-1.18),(14,-.691),(96,-.691),(108,-.234),(116,-.234),(126,.033)]}
            hands=[(1,.26,1.08,1.18),(55,.35,1.12,1.04),(80,.205,1.01,1.7),(106,.01,1.17,1.68),(120,-.29,1.01,2.36),(157,.026,.92,2.61),(192,.117,.94,2.76)]
            guard=[(1,.494,1.13,.08),(47,.47,1.21,.04),(70,.471,1.425,-.17),(76,.471,1.425,-.17),(80,.301,1.32,-.34),(95,.45,1.21,-.08),(108,.31,1.25,.04),(116,.646,1.31,.02),(125,.58,1.18,.13),(145,.47,1.05,.14),(192,.414,1.091,.22)]
        for frame in range(1,193):
            for a,b,u,v in zip([1,clash,bash,knee],[clash,bash,knee,192],[1,76,116,160],[76,116,160,192]):
                if frame<=b:
                    f=u+(frame-a)*(v-u)/max(1,b-a)
                    break
            x,z,lean=sample(f,path)
            breath=sin(f*.34)*.011
            hip=V((x,0,z+breath*.35))
            twist=.09*sin(f*.14)
            if bronze:
                twist+=sample(f,[(1,-.18),(54,-.17),(66,-.54),(76,.49),(94,.09),(116,.01),(131,-.35),(160,.13),(192,.05)])[0]
            orient=(0,lean+breath,twist)
            pose(chest,frame,hip,orient)
            pose(head,frame,head.location,(0,-lean*.74+.05+(.22 if f>145 else 0)*min(1,(f-145)/14),-twist*.86))
            for side,(thigh,calf,foot,arm,wrist,palm) in limbs.items():
                footx,lift=step(f,feet[side])
                down=max(0,min(1,(f-147)/13)) if bronze and side==-1 else 0
                ankle=V((footx,side*.157,.079+lift+.09*down))
                pose(foot,frame,ankle,(0,down*1.14,side*.13))
                reach(frame,thigh,calf,hip+V((0,side*.104,0)),ankle,V((1,side*.16,-down*.85)),.43)
                shoulder=hip+Euler(orient).to_matrix()@V((0,side*.213,.48))
                hx,hz,pitch=sample(f,hands if side==-1 else guard)
                hand=V((x+hx,side*(.28 if side==-1 else .185),hz+breath))
                pose(palm,frame,hand,(0,pitch,side*.07 if side==-1 else .46))
                reach(frame,arm,wrist,shoulder,hand,V((-.66,side*.48,-1)),.319)
    bpy.context.scene.frame_set(28)
