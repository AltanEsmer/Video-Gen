#include <metal_stdlib>
using namespace metal;

struct Surface {
    float4 clip [[position]];
    float3 p, local, n, albedo, eye;
    float2 ndc;
    float kind [[flat]];
    uint id [[flat]];
};

float2 turn(float2 p, float angle) {
    return float2(p.x*cos(angle)-p.y*sin(angle),p.x*sin(angle)+p.y*cos(angle));
}

float cornerTime(float4 u) {
    float d = u.y-2.5;
    return d * mix(u.w, 0.80, smoothstep(0.0, 3.2, abs(d)));
}

float travel(float4 u) {
    if (u.x==2) return cornerTime(u)*47.;
    // The finish uses the same winning-frame cue as the crowd sound.
    if (u.x==5) return (u.y-u.w)*78.-2.68;
    return u.y*67.;
}

float2 offset(uint car,float4 u) {
    float t=u.y, c=cornerTime(u);
    if(car==1) return float2(0);
    bool white=car==2;
    switch(int(u.x)){
        case 0: return white?float2(-2,33):float2(2,52);
        case 1:
            return white
                ? float2(mix(2.40,2.78,smoothstep(2.6,5.,t)),21.-3.22*t)
                : float2(-2.65+.80*smoothstep(2.3,5.,t),30.-3.85*t);
        case 2: return white?float2(2.70,-5.5*c-1.0):float2(1.6,20-1.2*t);
        case 3: return white?float2(-1.9,-9-t):float2(1.65,14-t);
        case 4: return white?float2(-1.3,-15.0-1.6*t):float2(2.82,11.2-4.9*t);
        default: return white?float2(-1.2,-19-1.95*t):float2(2.8,-10.25-1.5*t);
    }
}

float bend(float z, float4 u) {
    float k=u.x==2?0.0034:u.x==1?0.00055:u.x==3?-0.0016:u.x==4?0.001*(1.-u.y/5.):0.;
    return k*z*z/(1.+abs(z)*0.004);
}

float steeringInput(float4 u) {
    float steer=max(0.,u.y-u.z-.090);
    return -.46*sin(7.*steer)*exp(-2.10*steer);
}

float driverSlip(float4 u) {
    if(u.x!=3) return 0.;
    float t=max(0.,u.y-u.z-.025);
    return .035*sin(5.15*t)*exp(-1.95*t);
}

struct Rig {float3 eye, target; float focal;};
Rig camera(float4 u){
    float t=u.y,s=travel(u);
    Rig r;
    switch(int(u.x)){
        case 0:
            r={float3(-1.11-.052*t,.255+.035*t,.81-.042*t),
                float3(-.77+.023*t,.321+.009*t,1.72),1.70-.051*t};
            break;
        case 1: {
            float approach = smoothstep(2.7,5.,t);
            float pitch = 0.014*sin(t*12.) + 0.008*sin(t*25.);
            r={float3(0.019+0.012*sin(t*3.2),1.083+pitch*.13,-0.12),
               float3(0.06+0.43*approach,0.53+pitch,9.0),1.82+0.13*approach};
            break;
        }
        case 2: {
            // Fixed trackside position and a gentle pan with room for both cars.
            float anticipation=-3.6*cornerTime(u);
            r={float3(-12+bend(-s,u),1.15,-s),
               float3(1.27,0.60,anticipation),
               clamp(length(float2(s,12.))/3.14,4.14,28.)};
            break;
        }
        case 3:
            if(t<u.z) {
                float drift=smoothstep(.15,max(.27,u.z-.08),t);
                r={float3(.016-.027*drift,.901+.005*drift,.183-.013*drift),
                   float3(-.007*drift,.895,-.055),4.31+.47*drift};
            }else{
                float reveal=smoothstep(u.z+.42,u.z+1.92,t);
                r={float3(-.027+.025*reveal,.942+.018*reveal,.025),
                   float3(0,.775+.135*reveal,.248+.31*reveal),1.27+.11*reveal};
            }
            break;
        case 4: {
            float lead=offset(3,u).y;
            float sweep=sin(t*.628319);
            float approach=1.-smoothstep(0.,1.4,t);
            r={float3(-8.8+1.4*sweep,1.12+.27*t,10.1+.36*lead),
                float3(1.10,.57,.45*lead+.22+1.23*approach+.72*exp(-1.45*(t-3.35)*(t-3.35))),2.46+1.24*sweep-.18*approach-.41*exp(-2.*(t-.91)*(t-.91))+1.08*exp(-1.35*(t-2.7)*(t-2.7))};
            break;
        }
        default: {
            if(t<u.z) {
                // Three-quarter view from the main grandstand. Follow the
                // winner loosely so the rivals and painted line stay visible.
                float range=61.-s;
                r={float3(-13.7,7.7,range),float3(.65,.39,-3.4),
                   clamp(length(float2(15.,range))/5.55,2.4,26.)};
            } else {
                // The camera continues forward but climbs and drifts left,
                // opening the frame as the cars pull away toward Abbey.
                float follow=t-u.z;
                float rise=smoothstep(0.,2.85,follow);
                r={float3(-7.6-7.5*rise,15.2+17.6*rise,-43.-16.1*follow),
                   float3(.8,1.25,-1.+11.9*rise),1.52-.08*rise};
            }
            break;
        }
    }
    float shake=0.00086*sin(t*92)+0.00052*sin(t*131);
    r.eye.y+=shake;
    return r;
}

vertex Surface projectRace(uint i [[vertex_id]],uint id [[instance_id]],
    device const float4 *mesh [[buffer(0)]],constant float4& u [[buffer(1)]]){
    Surface o={};
    Rig rig=camera(u);
    float3 f=normalize(rig.target-rig.eye),right=normalize(cross(float3(0,1,0),f)),up=cross(f,right);
    o.eye=rig.eye;
    o.id=id;
    if(id==4){
        float2 uv=float2(i==1?3:-1,i==2?3:-1);
        o.p=f*rig.focal+up*uv.y+right*(uv.x*16./9.);
        o.p.xz=turn(o.p.xz,-driverSlip(u));
        o.clip=float4(uv,0.99999,1);
        return o;
    }
    float4 p=mesh[3*i];
    float3 q=p.xyz, n=mesh[3*i+1].xyz;
    o.local=q;
    o.albedo=mesh[3*i+2].xyz;
    o.kind=p.w;
    if(id==0 && (p.w==30||p.w==31)) {
        q.z-=travel(u);
        if(u.x!=5)q.y=-1000.;
        if(p.w==31){
            float cloth=saturate((-p.x-8.98)/.78);
            float wave=sin(cloth*7.5-u.y*13.+p.y*4.6);
            q.z+=cloth*.15*wave;
            q.y+=cloth*(.19*sin(u.y*9.4)+.036*wave);
            n=normalize(float3(-.20*wave,.075*cloth,1.));
        }
    }else if(id==0 && p.w==14) {
        float seed=p.x*100.;
        // The floor skims the asphalt briefly. Hot fragments trail and cool
        // close to the road as the car pulls away from their contact point.
        float start=2.35 + .21*fract(seed*.618);
        float lifetime=.032 + .031*fract(seed*.414);
        float age=(u.y-start)/lifetime;
        float offset=fract(seed*.713)-.5;
        q=float3(-.38+offset*.55+age*offset*.15,
                 .010+p.y*.36+sin(saturate(age)*3.14159)*(.008+.032*abs(offset)),
                 -.98-age*min(1.1, 21.*lifetime)-p.z*.51);
        o.albedo=float3(1.65,.43,.075)*powr(1.-saturate(age),2.);
        if(u.x!=2||age<0.||age>=1.||u.w>.88)q.y=-1.;
    }else if(id==0){
        q.z-=fmod(travel(u),5.);
        if(p.w==12 || p.w==13){
            // A vertical pit façade, a shallower rake in the bleachers.
            bool pits=q.x>0. && u.x>=4.;
            if(p.w==12)q.x=sign(q.x)*(18.+(q.y-1.)*(pits?.04:.61));
            if(p.w==13 && abs(q.x)>24.) q.x=sign(q.x)*(pits?24.:26.);
            if(p.w==13 && abs(q.x)>22. && q.y>=13.)q.y=pits?13.25:12.9;
        }
        q.x+=bend(q.z,u);
    }else{
        if((p.w==21||p.w==3) && !(u.x==3||u.x==1)){
            q.y+=.047+.006*sin(u.y*13.);
        }
        float2 pos=offset(id,u);
        float phase = cornerTime(u) + pos.y/47.;
        float load=u.x==2?exp(-phase*phase*3.8):0.;
        if(p.w==2){
            float bumps=u.x==0 ? .0013*sin(u.y*73.)+.0011*sin(u.y*117.) : 0.;
            float compression=.009+bumps+load*(q.x<0 ? .018 : .005);
            float contact=1.-smoothstep(.013,.113,q.y);
            q.x+=sign(q.x)*compression*.43*contact;
            q.y=max(.0015,q.y-compression);
        }else{
            bool wheelPart=(p.w>=4&&p.w<=6)||(p.w>=18&&p.w<=20);
            if(u.x==3 && wheelPart){
                float dt=u.y-u.z;
                float angle=steeringInput(u);
                q.xy=turn(q.xy-float2(0,0.78),angle)+float2(0,0.78);
                n.xy=turn(n.xy,angle);
                if(p.w==20 && p.x>.10)
                    q.z-=.007*smoothstep(-.012,.013,dt)*(1.-smoothstep(.028,.075,dt));
            }
            // Pitch on turn-in, roll onto the outside tyres, then rebound.
            float settle=0.;
            if(u.x==2){
                float braking=exp(-powr(abs(phase+.24)*2.9,2.));
                float recover=max(0.,phase-.26);
                float rebound=recover*.064*exp(-7.*recover)*sin(recover*16.);
                settle=-.024*load-.007*q.z*braking+.016*q.x*load+rebound;
                n=normalize(n+float3(-.016*n.y*load,0.,.007*n.y*braking));
            }
            q.y+=settle+.0015*sin(65.*u.y+float(id));
        }
        if((u.x==2||u.x==3) && p.w==2 && p.z>0.) {
            float2 hub=float2(copysign(.815,p.x),1.745);
            float steer=u.x==2 ? -.025*exp(-phase*phase*.23) : .084*steeringInput(u);
            q.xz=turn(q.xz-hub,steer)+hub;
            n.xz=turn(n.xz,steer);
        }
        float yaw=-(bend(pos.y+0.5,u)-bend(pos.y-0.5,u));
        q.xz=turn(q.xz,yaw)+pos+float2(bend(pos.y,u),0);
        n.xz=turn(n.xz,yaw);
    }
    float3 d=q-rig.eye;
    // The cockpit stays attached to the car as its heading slips and settles.
    if(id!=1) d.xz=turn(d.xz,driverSlip(u));
    float z=dot(d,f);
    if(u.x==1 && z>4. && id!=1){
        // Refract geometry only behind the rivals' exhaust outlets. Keep the
        // halo and tyre silhouettes stable as the narrow plumes trail back.
        for(uint rival=2; rival<=3; rival++){
            float2 position=offset(rival,u);
            float behind=position.y-1.6-q.z;
            float spread=0.28+0.045*max(behind,0.);
            float localX=q.x-bend(q.z,u)-position.x+0.084*behind;
            float plume=smoothstep(-.30,.65,behind)*(1.-smoothstep(4.,12.,behind))
                       *exp(-powr(abs(localX)/spread,2.))
                       *exp(-powr(abs(q.y-.31-.025*behind)/.31,2.));
            float phase=(q.z+travel(u))*.93+q.y*19.-u.y*141.;
            d.x+=plume*.037*(sin(phase)+.35*sin(2.13*phase+q.x*13.));
            d.y+=plume*.019*sin(1.53*phase+q.x*8.);
        }
    }
    o.clip=float4(dot(d,right)*rig.focal*9./16.,dot(d,up)*rig.focal,z-0.023,z);
    o.p=q;
    o.n=n;
    return o;
}

float hash(float2 p) {
    float3 q=fract(p.xyx*float3(.1031,.1030,.0973));
    q+=dot(q,q.yzx+33.33);
    return fract((q.x+q.y)*q.z);
}
constant float3 sun=float3(-0.648,0.313,0.694);
float3 sky(float3 dir) {
    float h=max(dir.y,0.);
    float3 c=mix(float3(1.07,.883,.71),float3(.064,.231,.51),sqrt(saturate(h*1.83)));
    float a=saturate(dot(dir,sun));
    c+=float3(.62,.54,.41)*smoothstep(.2,.82,sin(dir.x*16.+dir.y*33.)*.18+sin(dir.z*25.+dir.y*62.)*.09+sin(dir.y*36.)*.21+.21);
    return c+float3(1,.65,.31)*(0.55*powr(a,8.)+2.7*powr(a,200.)+20.*smoothstep(.99985,1.,a));
}

// Keep aggregate and loose rubber in track coordinates. Filtering out details
// smaller than a pixel keeps the asphalt stable under the telephoto pan.
float stoneNoise(float2 p, float footprint, float cell) {
    float2 g=p/cell;
    float2 f=fract(g);
    f=f*f*(3.-2.*f);
    float2 i=floor(g);
    float a=mix(hash(i),hash(i+float2(1,0)),f.x);
    float b=mix(hash(i+float2(0,1)),hash(i+1.),f.x);
    return .5+(mix(a,b,f.y)-.5)*(1.-smoothstep(.42,1.55,footprint/cell));
}

float rectangle(float2 p,float2 halfSize) {
    float2 q=abs(p)-halfSize;
    return length(max(q,0.))+min(0.,max(q.x,q.y));
}

float silhouette(float2 p, float4 u, uint id) {
    float2 centre=offset(id,u);
    float yaw=-(bend(centre.y+.5,u)-bend(centre.y-.5,u));
    float2 away=-sun.xz/sun.y;
    float2 ray=turn(p-centre,yaw*-1.);
    float2 cast=turn(away,yaw*-1.);
    float core=rectangle(ray-cast*.23-float2(0,-.17),float2(.58,1.57));
    float nose=rectangle(ray-cast*.11-float2(0,2.04),float2(.34,.61));
    float front=rectangle(ray-cast*.15-float2(0,2.54),float2(.94,.15));
    float rear=rectangle(ray-cast*.77-float2(0,-2.18),float2(.58,.27));
    float frontTyre=rectangle(float2(abs(ray.x-cast.x*.31)-.815,ray.y-cast.y*.31-1.745),
                              float2(.151,.29));
    float rearTyre=rectangle(float2(abs(ray.x-cast.x*.33)-.815,ray.y-cast.y*.33+1.805),
                             float2(.182,.31));
    float canopy=rectangle(ray-cast*.46-float2(0,-.52),float2(.37,1.30));
    float body=smoothstep(-.13,.19,min(min(core,nose),min(min(front,rear),canopy)));
    float tyres=smoothstep(-.05,.15,min(frontTyre,rearTyre));
    float2 contacts=float2(abs(ray.x)-.815,min(abs(ray.y-1.745),abs(ray.y+1.805)));
    float contact=smoothstep(-.025,.105,rectangle(contacts,float2(.14,.08)));
    float floor=smoothstep(0.,.19,rectangle(ray-float2(0,-.38),float2(.59,1.58)));
    return (.27+.73*min(body,tyres))*(.54+.46*min(contact,floor));
}

float3 road(float3 p,float4 u,float3 view) {
    float2 uv=float2(p.x-bend(p.z,u),p.z+travel(u));
    float edge=abs(uv.x);
    float footprint=max(length(dfdx(uv)),length(dfdy(uv)));
    float px=clamp(footprint*.7,.002,.25);
    float coarse=stoneNoise(uv,footprint,.061);
    float grit=stoneNoise(uv+18.47,footprint,.013);
    float mottling=stoneNoise(uv,footprint,.62);
    float broad=stoneNoise(uv+33.3,footprint,4.3);
    float racingLine=u.x==2 ? .82-.75*tanh((uv.y-1.)*.071) : .59;
    float worn=exp(-powr(abs(uv.x-racingLine)*.76,2.));
    float tyreMarks=stoneNoise(uv*float2(2.2,.055)+81.,footprint,.26);
    float traction=worn*mix(.11,.35,tyreMarks);
    float3 c=float3(.091,.096,.106)*mix(.57,1.33,.42*coarse+.37*grit+.21*mottling);
    c*=1.-traction+.27*(broad-.5);

    // Rubber marbles collect beyond the racing line, especially at turn-out.
    if(edge>2.65&&edge<7.18&&footprint<.057) {
        float2 id=floor(uv/.075);
        float r=hash(id+113.2);
        float2 chip=fract(uv/.075)-float2(.25+.49*r,.19+.60*hash(id+12.1));
        chip=turn(chip,r*6.28);
        float radius=length(chip*float2(1.75,1.));
        float scatter=smoothstep(.72,.95,r)*smoothstep(2.65,5.1,edge)*
            (1.-smoothstep(.02,.057,footprint));
        c*=1.-.73*scatter*(1.-smoothstep(.14,.22,radius));
    }

    float line=smoothstep(6.96-px,6.96+px,edge)*(1.-smoothstep(7.10-px,7.10+px,edge));
    float3 paint=float3(.71,.74,.72)*mix(.65,.97,.55*coarse+.45*grit);
    c=mix(c,paint,line*.94);

    float kerb=smoothstep(7.15-px,7.15+px,edge)*(1.-smoothstep(8.38-px,8.38+px,edge));
    float z=uv.y+.008*sin(uv.x*15.);
    float section=abs(fract(z/4.)-.5)*4.;
    float white=1.-smoothstep(.97-px,.97+px,section);
    float grooves=1.-.11*powr(.5+.5*cos(z*83.),6.)*(1.-smoothstep(.025,.08,footprint));
    float3 stripes=mix(float3(.038,.041,.046),paint,white)*grooves;
    c=mix(c,stripes,kerb);

    float runoff=smoothstep(8.38-px,8.38+px,edge)*(1.-smoothstep(9.63-px,9.63+px,edge));
    c=mix(c,float3(.024,.121,.083)*(.77+.27*coarse+.13*mottling),runoff);
    float verge=smoothstep(9.62-px,9.72+px,edge);
    float3 grass=mix(float3(.056,.085,.025),float3(.118,.154,.052),mottling*.65+broad*.35);
    c=mix(c,grass*(.75+.32*grit+.26*coarse),verge);

    if(u.x==5&&edge<7.){
        float checkerX=abs(fract(uv.x/.64)-.5)*.64;
        float xTile=smoothstep(.16-px,.16+px,checkerX);
        float yTile=smoothstep(-px,px,uv.y);
        float stripe=(xTile+yTile-2.*xTile*yTile)*(1.-smoothstep(.32-px,.32+px,abs(uv.y)));
        float boundary=1.-smoothstep(.027-px,.027+px,abs(abs(uv.y)-.32));
        float boxX=abs(edge-3.4);
        float boxZ=fract((uv.y+(uv.x>0.?8.:0.))/16.)*16.;
        float grid=smoothstep(-173.,-172.,uv.y)*(1.-smoothstep(-2.,-1.,uv.y));
        float startBox=max(min(1.-smoothstep(.055-px,.055+px,abs(boxX-1.33)),
                               1.-smoothstep(3.1-px,3.1+px,boxZ)),
                           min(1.-smoothstep(1.38-px,1.38+px,boxX),
                               1.-smoothstep(.14-px,.14+px,boxZ)));
        c=mix(c,paint*1.24,max(max(stripe,boundary),grid*startBox*.62));
    }
    float shade=1.;
    if(edge<9.){
        for(uint i=1;i<=3;i++) {
            float2 origin=offset(i,u);
            if(abs(p.z-origin.y)<5.2)shade*=silhouette(float2(uv.x,p.z),u,i);
        }
    }
    if(u.x==5 && edge<9.5) {
        float gantryShadow=-12.4-6.46*sun.z/sun.y;
        shade*=.64+.36*smoothstep(.22,.74,abs(uv.y-gantryShadow));
    }
    // Long shafts of light from the grandstand trusses and roof.
    float occluder=sin((uv.y+uv.x)*.084)+.4*sin((uv.y+uv.x)*.042);
    float truss=abs(fract((uv.x+uv.y)*.105)-.5);
    float laneShade=smoothstep(-.45,.55,-uv.x-2.9+1.5*occluder);
    shade*=1.-.7*laneShade-.36*(1.-smoothstep(.0,.034,truss))*smoothstep(-2.,1.,-uv.x);
    float3 n=normalize(float3((coarse-.5)*.11,1.,(grit-.5)*.12));
    float gloss=powr(saturate(dot(reflect(-view,n),sun)),47.);
    float3 direct=float3(1.11,.90,.70)*shade;
    float3 ambient=float3(.22,.28,.36);
    return c*(direct+ambient)+gloss*shade*float3(.19,.125,.061);
}

// A spherical environment supplies the distant skyline and moves across the clear coat.
constexpr sampler horizonSampler(coord::normalized,filter::linear,mip_filter::linear,address::repeat);
float3 horizon(float3 d,texture2d<float> dome,float blur){
    float2 uv=float2(.484+atan2(d.x,d.z)*.159155,.544-asin(clamp(d.y,-1.,1.))*.44);
    float3 c=dome.sample(horizonSampler,uv,level(blur)).rgb;
    float hot=saturate(dot(d,sun));
    return c*1.52+float3(1,.68,.36)*(.52*powr(hot,48.)+11.*powr(hot,497.));
}

float3 venue(Surface o,float4 u,texture2d<float> seating){
    float3 p=o.p;
    float z=p.z+travel(u), y=p.y;
    bool stowe=u.x<4;
    float trackX=p.x-bend(p.z,u);
    bool pit=trackX>0 && !stowe;
    float section=fract((z+38.)/142.);
    if(stowe && o.kind!=11 && (trackX>0 && u.x!=2))discard_fragment();
    if(stowe && u.x==2 && o.kind!=11 && abs(z)>70.)discard_fragment();
    if(stowe && u.x!=2 && o.kind!=11 && section>.75)discard_fragment();
    if(o.kind==11){
        // Resolve the links to a net coverage below a pixel, preserving fence posts.
        float post=abs(fract(z/3.5)-.5);
        if(y>1.08){
            float wire=min(abs(fract(z*4.+y*4.)-.5),abs(fract(z*4.-y*4.)-.5));
            if(post>.009 && (wire>.021 || fwidth(z)>.055))discard_fragment();
            return float3(.073,.071,.068)*(.72+.45*sin(z*31.));
        }
        float joint=abs(fract(z*.22)-.5);
        float3 concrete=float3(.40,.37,.33)*(.78+.18*hash(floor(float2(z,y)*39.)));
        if(joint<.004)concrete*=.32;
        float3 rail=float3(.18,.19,.207)*(.7+.24*sin(y*44.)+.18*sin(y*88.));
        return mix(stowe?rail:concrete,float3(.056,.05,.043),.52*(1.-smoothstep(.0,.48,y)));
    }
    if(o.kind==12){
        float2 uv=float2(z/(pit?46.:38.),mix(pit?.996:.478,pit?.49:.004,saturate((y-1.)/11.)));
        float distanceToRig=distance(p,o.eye);
        float blur=u.x==0||u.x==3?3.5:(u.x==2?1.95:1.15);
        float3 tex=seating.sample(horizonSampler,uv,level(clamp(log2(distanceToRig/24.)+blur,1.,5.))).rgb;
        float sunPatch=.72+.28*smoothstep(-.4,.4,sin(.073*z)-.22*y+1.);
        return tex*sunPatch*(pit?.91:.58)*float3(1.05,1.,1.02)+.005;
    }
    if(y<11.85) return float3(.06,.068,.071);
    float corrugation=.72+.14*cos(z*29.)+.12*cos(z*37.);
    if(abs(trackX)<16.1)return float3(.49,.48,.435)*corrugation;
    return (o.eye.y>y ? float3(.29,.30,.32) : float3(.059,.062,.07))*corrugation;
}

float3 car(Surface o,float4 u,float3 view,texture2d<float> visor,texture2d<float> dome,texture2d<float> seating){
    float3 n=normalize(o.n);
    if(dot(n,view)<0)n=-n;
    float3 reflection=reflect(-view,n);
    float3 c=o.albedo;
    float3 l=o.local;
    if(o.kind==1){
        if(o.id==2)c=l.y<.38||l.z < -2.1 ? float3(.024,.094,.92):float3(.94,.94,.96);
        if(o.id==3)c=float3(.79,.014,.018);
        if(abs(l.x)<.046&&l.z>1.)c=float3(.04);
        if(o.id==1 && l.y>.38 && l.z>.98){
            float seam=l.z-1.16+.15*abs(l.x);
            c*=mix(.48,1.,smoothstep(.001,.006+fwidth(seam),abs(seam)));
            float screw=length(float2(abs(l.x)-.108,l.z-1.13));
            c=mix(c,float3(.21,.22,.24),1.-smoothstep(.004,.009+fwidth(screw),screw));
        }
        if(abs(l.x)>.5 && l.y<.43+.146*l.z)c=float3(.017,.021,.029);
        if(l.z<-.58 && l.y>.60-.18*l.z && l.y<.66-.18*l.z)c=float3(.019);
        if(l.z< -2. && l.y>.80)c*=.48;
    }
    if(o.kind==2){
        float2 axle=l.yz-float2(.36,l.z>0 ? 1.745 : -1.805);
        float radius=length(axle);
        float spin=atan2(axle.y,axle.x)-travel(u)/.36;
        float across=abs(l.x)-.815;
        float strip=fwidth(spin);
        float rubber=.020;
        float roughness=.67;
        if(radius>.325){
            // Short circumferential scuffs and picked-up rubber across the worn shoulder.
            float2 wear=float2(across*390.+1.9*sin(spin*17.),spin*44.);
            float scuff=hash(floor(wear));
            float pickup=hash(floor(float2(across*189.,spin*53.)));
            float patch=smoothstep(.73,.97,pickup)*(1.-smoothstep(.010,.060,strip));
            float shoulder=smoothstep(.071,.148,abs(across));
            float rash=smoothstep(.48,.91,scuff)*(.29+.71*shoulder);
            rubber=.022+.016*rash+.037*patch+.008*shoulder;
            roughness=.49+.28*rash;
        }else if(radius>.239){
            float ribs=.003*cos(615.*radius)+.0018*cos(1040.*radius);
            float cast=hash(floor(float2(radius*315.,spin*28.)));
            rubber=.017+ribs+.007*cast;
            float segments=smoothstep(.24,.45,sin(7.*spin+.3));
            float raised=smoothstep(.278,.281,radius)*(1.-smoothstep(.287,.290,radius));
            c=float3(.58,.305,.050)*segments*raised;
            rubber+=.005*smoothstep(.301,.306,radius)*(1.-smoothstep(.310,.316,radius));
        }else{
            float bead=smoothstep(.204,.210,radius)*(1.-smoothstep(.222,.231,radius));
            float spokes=powr(abs(cos(6.*spin+.85*radius)),5.);
            float hub=1.-smoothstep(.041,.062,radius);
            rubber=.013+.025*spokes+.115*bead+.090*hub;
            roughness=.33;
        }
        float ndl=max(0.,dot(n,sun));
        float fresnel=powr(1.-saturate(dot(view,n)),4.);
        float3 ambient=mix(float3(.047,.050,.054),sky(reflection),smoothstep(-.27,.20,reflection.y));
        float spec=powr(saturate(dot(reflection,sun)),mix(111.,13.,roughness));
        float3 reflected=ambient*(.014+.079*fresnel)*(1.09-.53*roughness);
        float3 lamp=float3(1.86,1.30,.84)*ndl+float3(.28,.306,.34);
        float contact=mix(.56,1.,smoothstep(.001,.12,o.p.y));
        float3 markings=radius>.239&&radius<=.325 ? c : float3(0.);
        return ((float3(rubber*.97,rubber,rubber*1.04)+markings)*lamp
            +reflected+float3(.26,.17,.10)*spec*(1.-roughness))*contact;
    }
    if(o.kind==8){
        // Crossed tow directions on the suspension links. Recede to matte at distance.
        float2 fibres=float2(l.x+l.z,l.x-l.z)*670.;
        float2 cell=floor(fibres);
        float direction=fmod(abs(cell.x+cell.y),2.);
        float tow=mix(sin(fibres.x*3.14159),sin(fibres.y*3.14159),direction);
        float visible=1.-smoothstep(.36,1.22,max(fwidth(fibres.x),fwidth(fibres.y)));
        float glint=powr(saturate(dot(reflection,sun)),52.);
        float diffuse=saturate(dot(n,sun));
        return float3(.021,.024,.026)*(.57+1.23*diffuse+.30*tow*visible)
            +sky(reflection)*(.026+.009*tow*visible)+float3(.28,.164,.071)*glint;
    }
    if(o.kind==3){
        if(u.x==3&&u.y<u.z){
            constexpr sampler linearFilter(coord::normalized,filter::linear,address::clamp_to_edge);
            float2 uv=float2(.545-l.x*6.86,.53-(l.y-.895)*9.24);
            float search=smoothstep(.31,.77,u.y)-.56*smoothstep(1.34,1.93,u.y);
            float2 left=(uv-float2(.280,.52))*float2(23.,31.);
            float2 right=(uv-float2(.815,.52))*float2(23.,31.);
            float weight=max(exp(-dot(left,left)),exp(-dot(right,right)));
            uv+=float2(-.017*search,.004*search)*weight;
            float3 face=visor.sample(linearFilter,uv).rgb;
            float2 aperture=float2(l.x/.097,(l.y-.895)/.0435);
            float edge=smoothstep(.48,.74,dot(aperture,aperture));
            float gasket=smoothstep(.94,1.10,dot(aperture,aperture));
            float brow=1.-smoothstep(.911,.947,l.y);
            float sweep=.88+.16*smoothstep(-.14,.11,l.x+.05*sin(u.y*2.7));

            float3 glassRay=reflection;
            glassRay.xz=turn(glassRay.xz,.18*sin(u.y*1.1));
            float fresnel=powr(1.-saturate(dot(view,n)),3.45);
            float veilBand=exp(-powr(abs(glassRay.y+.027+.036*cos(u.y*1.7+glassRay.x*2.))*9.5,2.));
            float shadowBar=.46+.54*smoothstep(-.19,.74,sin(glassRay.x*8.+u.y*3.6));
            float3 glance=horizon(glassRay,dome,1.08)*(.053+.172*fresnel+.048*veilBand*shadowBar)
                *mix(.62,1.22,smoothstep(.904,.939,l.y));
            float sunGlint=powr(saturate(dot(glassRay,sun)),130.);
            float3 glass=mix(face*(.77+.09*brow)*sweep,float3(.009,.011,.014),edge);
            float skyline=smoothstep(.001,.036,l.y-.894);
            float2 reflected=float2(glassRay.x*.16+travel(u)*.003,.39-glassRay.y*.23);
            float3 tribune=seating.sample(horizonSampler,reflected,level(2.4)).rgb;
            glass+=tribune*.19*skyline+glance+float3(1.,.71,.42)*sunGlint*.36;
            return mix(glass,float3(.009,.011,.014)+horizon(glassRay,dome,1.35)*.071,gasket);
        }
        return sky(reflection)*.18;
    }
    if(o.kind==21){
        float band=l.y+0.15*l.z+.018*abs(l.x);
        float mask=1.-smoothstep(.704,.726,band);
        float pin=smoothstep(.735,.738,band)*(1.-smoothstep(.741,.744,band));
        if(o.id==2)c=float3(.052,.15,.87);
        if(o.id==3)c=float3(.94,.89,.76);
        float3 paint=mix(c*float3(.88,.52,.45),float3(.024,.033,.044),mask);
        paint=mix(paint,float3(.77,.74,.66),pin*.85);
        float facing=saturate(dot(view,n));
        float flake=hash(floor(l.xy*1100.))-.5;
        float diffuse=.42+.90*saturate(dot(n,sun));
        float spec=powr(saturate(dot(reflection,sun)),78.);
        return paint*diffuse*(1.+.022*flake)
            +sky(reflection)*(.042+.16*powr(1.-facing,3.8))+float3(1.05,.82,.59)*spec;
    }
    if(o.kind==4||o.kind==18||o.kind==20){
        bool fabric=o.kind==18;
        float2 fibres=(fabric?l.xy:l.xy+l.z*.22)*(fabric?890.:640.);
        float shade=sin(fibres.x+fibres.y)*sin(fibres.x-fibres.y);
        float filter=1.-saturate(length(fwidth(fibres))*.38);
        float spec=powr(saturate(dot(reflection,sun)),fabric?22.:61.);
        float3 base=c*(.74+.68*saturate(dot(n,sun))+.27*shade*filter);
        if(fabric){
            float seam=l.z-.172+.047*abs(l.x);
            float stitch=fract(l.y*465.+l.x*32.);
            base+=float3(.37,.21,.115)*step(.70,stitch)*(1.-smoothstep(.0008,.0019,abs(seam)));
        }
        return base+sky(reflection)*(fabric?.016:.044)+spec*(fabric?.058:.17);
    }
    if(o.kind==5){
        float2 uv=(l.xy-float2(0.,.782))/float2(.132,.072)+.5;
        float2 digit=abs((uv-float2(.50,.50))*float2(1.0,.65));
        float dx=uv.x-.50,dy=uv.y-.50;
        bool six=u.x==3&&u.y>=u.z;
        bool horizontal=digit.x<.072 && (abs(dy)<.024||abs(abs(dy)-.26)<.024);
        bool vertical=abs(digit.x-.086)<.012&&abs(dy)>.045&&abs(dy)<.235
                      && (dx<0. ? dy>0.||six : dy<0.);
        float3 ink=float3(.012,.035,.038);
        float3 screen=ink+float3(.22,.62,.56)*float(horizontal||vertical);
        float bar=min(abs(fract(uv.x*21.)-.5),abs(fract(uv.x*33.)-.5));
        if((uv.y>.85||uv.y<.14)&&uv.x>.11&&uv.x<.89&&bar<.16)
            screen+=float3(.15,.43,.36);
        if(uv.x>.08&&uv.x<.28&&uv.y>.34&&uv.y<.70&&fract(uv.y*34.)<.30)
            screen+=float3(.083,.32,.28);
        if(uv.x>.72&&uv.x<.92&&uv.y>.36&&uv.y<.68&&fract(uv.y*28.)<.28)
            screen+=float3(.24,.25,.12);
        return screen+sky(reflection)*.035;
    }
    if(o.kind==6){
        float drop=u.x==3 ? smoothstep(-.040,.015,u.y-u.z)*(1.-smoothstep(.029,.83,u.y-u.z)) : 0.;
        return mix(c*.09,c*1.39,step(abs(l.x+.08),.154-.085*drop));
    }
    if(o.kind==19)return c*(.44+.64*saturate(dot(n,sun)))+sky(reflection)*.031;
    if(o.kind==7)return c*1.9;
    float diffuse=saturate(dot(n,sun));
    float ndv=saturate(dot(n,view));
    float fresnel=powr(1.-ndv,5.);
    float3 shine=horizon(reflection,dome,1.52);
    // Reflect grandstands and dark ground at grazing angles. Small moving
    // reflections carry the car's speed through the painted surfaces.
    float side=max(.05,abs(reflection.x));
    float elevation=o.p.y+reflection.y*18./side;
    float along=o.p.z+travel(u)+reflection.z*18./side;
    float2 uv=float2(along*.0263,.47-clamp(elevation,0.,12.)*.038);
    float3 crowd=seating.sample(horizonSampler,uv,level(3.7)).rgb;
    float edge=smoothstep(.12,.28,side)*(1.-smoothstep(10.,12.5,elevation));
    shine=mix(shine,crowd*.55,edge);
    shine=mix(float3(.061,.060,.057),shine,smoothstep(-.11,.02,reflection.y));
    float ao=smoothstep(-.08,.54,o.p.y);
    float3 light=float3(.19,.225,.264)*(.68+.31*n.y)+float3(1.32,.95,.61)*diffuse;
    float ndh=saturate(dot(n,normalize(sun+view)));
    float spec=powr(ndh,426.)*4.1+powr(ndh,38.)*.21;
    float3 glint=float3(1.,.79,.58)*spec;
    if(o.kind==1){
        float panel=abs(l.z+.13*l.y+.64);
        c*=mix(.32,1.,smoothstep(.0012,.003+fwidth(panel),panel));
        if(o.id==1)c*=float3(.98,.68,.51);
        float seam=abs(l.y-.429-.113*l.z);
        if(abs(l.x)>.55 && l.z<.4 && seam<.012)c=float3(.008,.009,.012);
        float lip=abs(l.y-.539-.078*l.z);
        if(l.z<-.28 && l.z>-.89 && abs(l.x)>.32 && lip<.021)c*=.13;
    }
    // Wheel, cockpit and wing occlusion on the painted bodywork.
    float3 toHub=float3(-.815,.36,l.z>0?1.745:-1.805)-l;
    float depth=dot(toHub,sun);
    float caster=length(toHub-depth*sun);
    float shadow=smoothstep(.04,.25,depth)*(1.-smoothstep(.26,.39,caster));
    float inner=(1.-smoothstep(.24,.43,abs(l.x)))*(1.-smoothstep(.22,.6,abs(l.z)));
    float darken=1.-.7*shadow;
    float3 paint=c*light*(1.-.52*fresnel)*darken+shine*(.095+.67*fresnel)+glint*darken;
    // Very fine clear-coat scratches catch grazing light on the sidepods.
    float2 scuffs=float2(l.z*240.+l.y*21.,l.y*957.-l.z*15.);
    float nick=smoothstep(.88,.998,hash(floor(scuffs)))*(1.-saturate(fwidth(scuffs.y)*.46));
    paint+=float3(.067,.041,.028)*nick*diffuse;
    paint*=mix(.54,1.,smoothstep(.05,.46,l.y));
    paint*=1.-.52*inner*(1.-smoothstep(.72,.86,l.y));
    if(o.kind==1 && abs(l.x)>.19 && l.z<.36 && l.y>.38){
        float slit=abs(fract((l.z+l.y*.65)*16.)-.5);
        float vents=smoothstep(-1.04,-.85,l.z)*(1.-smoothstep(-.36,-.28,l.z));
        paint*=1.-.61*vents*(1.-smoothstep(.07,.17,slit));
    }
    return paint*mix(.37,1.,ao);
}

fragment float4 shadeRace(Surface o [[stage_in]],texture2d<float> visor [[texture(0)]],texture2d<float> dome [[texture(1)]],texture2d<float> seating [[texture(2)]],constant float4& u [[buffer(1)]]) {
    float3 v=normalize(o.eye-o.p);
    float3 c;
    if(o.id==4) {
        float3 d=normalize(o.p);
        c=horizon(d,dome,.25);
    }
    else{
        if(o.id>0)c=car(o,u,v,visor,dome,seating);
        else if(o.kind==30||o.kind==31){
            float3 n=normalize(o.n);
            if(dot(n,v)<0.)n=-n;
            float3 material=o.albedo;
            if(o.kind==31){
                float2 tile=floor((o.local.xy-float2(-9.76,2.81))/.11);
                float checks=fmod(abs(tile.x+tile.y),2.);
                material=mix(float3(.018,.021,.027),float3(.84,.84,.78),checks);
            }
            float diffuse=max(0.,dot(n,sun));
            c=material*(float3(.19,.24,.31)+float3(1.37,1.13,.91)*diffuse);
        }
        else if(o.kind==14)c=o.albedo;
        else if(o.kind==10)c=road(o.p,u,v);
        else c=venue(o,u,seating);
        c=mix(c,float3(.48,.436,.372),1.-exp(-distance(o.eye,o.p)*.00113));
    }
    float2 screen=float2(dot(-v,normalize(cross(float3(0,1,0),normalize(camera(u).target-o.eye)))),v.y);
    float vignette=1.-.38*saturate(dot(screen,screen)*1.6);
    float3 ray=o.id==4?normalize(o.p):-v;
    float veil=powr(saturate(dot(ray,sun)),12.);
    c=c*float3(1.04,1.,.966)+veil*float3(.053,.028,.012);
    return float4(c*vignette,1.);
}

// Convert linear Rec.709/sRGB scene primaries to BT.2020 before PQ encoding.
float3 gradeHDR(float3 light) {
    float3 c = float3(dot(light,float3(.627404,.329283,.043313)),
                      dot(light,float3(.069097,.919540,.011362)),
                      dot(light,float3(.016391,.088013,.895595)));
    // A unit scene value is diffuse white. Roll peak RGB smoothly from
    // 203 cd/m² toward the 1000 cd/m² mastering target, preserving hue.
    float3 nits = max(0.,c)*203.;
    float peak = max(nits.r,max(nits.g,nits.b));
    if(peak>203.) nits *= (203.+797.*(1.-exp(-(peak-203.)/797.)))/peak;
    // ST 2084 Perceptual Quantizer, with a 10,000 cd/m² scale.
    float3 p = powr(nits/10000.,float3(2610./16384.));
    return powr((3424./4096. + (2413./128.)*p)/(1. + (2392./128.)*p),float3(2523./32.));
}

kernel void exposeRace(texture2d<float,access::read> light [[texture(0)]],
    texture2d<float,access::read_write> sum [[texture(1)]],
    texture2d<float,access::write> output [[texture(2)]],
    constant uint4& sample [[buffer(0)]],uint2 xy [[thread_position_in_grid]]){
    float3 c=light.read(xy).rgb;
    if(sample.x>0)c+=sum.read(xy).rgb;
    if(sample.x+1<sample.y){
        sum.write(float4(c,1),xy);
        return;
    }
    c/=float(sample.y);
    if(sample.z!=0){
        output.write(float4(gradeHDR(c),1.),xy);
        return;
    }
    float3 x=max(0.,c*.84-0.005);
    float3 graded=saturate((x*(2.51*x+.03))/(x*(2.43*x+.59)+.14));
    float grain=(hash(float2(xy))-.5)*.021;
    output.write(float4(powr(graded,float3(1./2.2))+grain,1.),xy);
}
