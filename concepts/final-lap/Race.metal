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
    if (u.x==5) return (u.y-1.4)*78.;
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
        case 4: return white?float2(-1.3,-13-t):float2(2.82,9-3.85*t);
        default: return white?float2(-1.2,-19-1.95*t):float2(2.8,-10.25-1.5*t);
    }
}

float bend(float z, float4 u) {
    float k=u.x==2?0.0034:u.x==1?0.00055:u.x==3?-0.0016:u.x==4?0.001*(1.-u.y/5.):0.;
    return k*z*z/(1.+abs(z)*0.004);
}

struct Rig {float3 eye, target; float focal;};
Rig camera(float4 u){
    float t=u.y,s=travel(u);
    Rig r;
    switch(int(u.x)){
        case 0:
            r={float3(-0.99-0.065*t,0.227+0.065*t,0.86+0.093*t),float3(-0.791,0.344,1.69),1.78};
            break;
        case 1: {
            float approach = smoothstep(2.7,5.,t);
            float pitch = 0.014*sin(t*12.) + 0.008*sin(t*25.);
            r={float3(0.019+0.012*sin(t*3.2),1.083+pitch*.13,-0.12),
               float3(0.06+0.43*approach,0.53+pitch,9.0),1.82+0.13*approach};
            break;
        }
        case 2:
            r={float3(-12+bend(-s,u),1.22,-s),float3(1.1,0.57,-2.35*cornerTime(u)),clamp(length(float2(s,13.))/3.33,4.35,29.)};
            break;
        case 3:
            if(t<u.z) r={float3(0.009-0.008*t,0.895,0.198-0.012*t),float3(0,0.893,-0.08),3.64};
            else r={float3(0,0.921,0.027),float3(0,0.80+0.13*smoothstep(u.z,4.35,t),0.258),1.35};
            break;
        case 4:
            r={float3(-9+2*sin(0.85*t),2.1+0.47*t,9-3.7*t),float3(1.05,0.57,4.5-1.925*t),2.03+0.57*sin(0.62*t)};
            break;
        default:
            if(t<u.z) r={float3(-12,6.8,59.-s),float3(.84,.55,-4.),clamp(length(float2(13.,63.-s))/4.95,2.1,30.)};
            else r={float3(-4-1.1*t,7+2.7*t,-27-(t-u.z)*31),float3(0,0,-12),2.05+0.29*(t-u.z)};
            break;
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
        o.clip=float4(uv,0.99999,1);
        return o;
    }
    float4 p=mesh[3*i];
    float3 q=p.xyz, n=mesh[3*i+1].xyz;
    o.local=q;
    o.albedo=mesh[3*i+2].xyz;
    o.kind=p.w;
    if(id==0 && p.w==14) {
        float seed=p.x*100.;
        float age=fract(u.y*4.3+seed*0.373);
        q=float3(-.25-.8*age-seed*.021,.021+p.y+.074*abs(sin(seed*8.14))*sin(age*3.14159),-1.6-age*3.-p.z);
        if(u.x!=2||abs(u.y-2.45)>.48||age>.49)q.y=-1;
    }else if(id==0){
        q.z-=fmod(travel(u),5.);
        q.x+=bend(q.z,u);
    }else{
        float2 pos=offset(id,u);
        float load=u.x==2?exp(-powr(abs(cornerTime(u))*1.6,2.)):0.;
        if(p.w==2){
            float compression=(0.007+load*(q.x<0?0.018:0.005));
            q.y=max(0.002,q.y-compression);
        }else{
            if(p.w>=4&&p.w<=6){
                float dt=u.y-u.z;
                float angle=u.x==3 ? 0.38*sin(dt*4)*exp(-1.1*abs(dt-0.72)):0.;
                q.xy=turn(q.xy-float2(0,0.78),angle)+float2(0,0.78);
            }
            q.y+=load*(-0.032+0.018*q.x)+0.0025*sin(95.*u.y+float(id));
        }
        float yaw=-(bend(pos.y+0.5,u)-bend(pos.y-0.5,u));
        q.xz=turn(q.xz,yaw)+pos+float2(bend(pos.y,u),0);
        n.xz=turn(n.xz,yaw);
    }
    float3 d=q-rig.eye;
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

float3 road(float3 p,float4 u) {
    float x=p.x-bend(p.z,u),z=p.z+travel(u);
    float a=abs(x);
    float spread=clamp(abs(p.z-camera(u).eye.z)*.001,.008,.25);
    float grain=hash(floor(float2(x/spread,z/max(.22,spread*2.))));
    float3 c=float3(.128,.134,.146)*(0.72+0.56*grain);
    c*=1.-0.23*exp(-abs(a-1.)*1.6)-0.115*exp(-abs(a-3.)*1.8);
    if(a>6.98)c=float3(.77,.78,.76);
    if(a>7.16)c=fmod(abs(floor(z/2.5)),2.)<1.?float3(.93,.93,.91):float3(.032,.036,.038);
    if(a>8.3)c=float3(.01,.32,.26);
    if(a>9.6)c=float3(.14,.164,.052)*(.69+.5*grain);
    if(u.x==5&&a<7.){
        if(abs(z)<.33)c=float3(.98);
        float boxX=abs(a-3.4),boxZ=fract(z/16.)*16.;
        if((abs(boxX-1.33)<.068&&boxZ<3.1)||(boxX<1.38&&boxZ<.14))c=float3(.72);
    }
    float mask=1.;
    for(uint i=1;i<=3;i++){
        float2 rel=float2(x,p.z)-offset(i,u);
        float2 sh=abs(rel-float2(.56,-.56));
        float hard=max(sh.x-1.13,sh.y-2.42);
        float under=max(abs(rel.x)-.89,abs(rel.y)-2.34);
        mask*=mix(.32,1.,smoothstep(-.15,.22,hard))*mix(.32,1.,smoothstep(-.15,.29,under));
    }
    float shade=mix(.44,1.,smoothstep(-.2,.25,x+4.0+1.6*sin(z*.049)));
    float fence=fract((z+x)*.1);
    if(fence<.021&&x<2.)shade*=.74;
    float glint=powr(saturate(dot(reflect(normalize(p-camera(u).eye),float3(0,1,0)),sun)),40.);
    return (c*float3(.91,.84,.83)+glint*float3(.37,.23,.09))*mask*shade;
}

float3 venue(Surface o,float4 u){
    float3 p=o.p;
    float z=p.z+travel(u), y=p.y;
    float3 c=float3(.22,.24,.25);
    bool stowe=u.x<4;
    if(stowe && abs(p.z)>88 && o.kind!=11)discard_fragment();
    if(stowe && o.kind!=11 && (fract((z+38.)/142.)>.54 || (p.x>0 && u.x!=2)))discard_fragment();
    if(stowe && o.kind==13 && p.x>0)discard_fragment();
    if(o.kind==13&&y>12.01 && abs(p.x)>17) return float3(.112,.127,.148)*(.88+.12*sin(z*3.));
    if(o.kind==11){
        if(y>1.08){
            if(fract(z/3.5)>.02 && fract(y*6.)>.07 && fract(z*5.)>.06)discard_fragment();
            return float3(.12);
        }
        float3 wall=mix(float3(.55,.53,.51),float3(.055,.058,.068),step(.68,fract(z/22.)));
        return wall*(.59+.05*sin(y*40.));
    }
    if(o.kind==12){
        if(p.x>0&&u.x>=4){
            float2 tile=fract(float2(z*.18,y*.31));
            return tile.x<.04||tile.y<.19 ? float3(.79,.80,.77):float3(.075,.145,.19);
        }
        float2 cell=float2(z*1.73,y*1.96);
        float h=hash(floor(cell));
        float2 st=fract(cell)-.5;
        float3 shirt=mix(float3(.024,.037,.063),float3(.44,.136,.049),step(.81,h));
        if(h<.24)shirt=float3(.245,.285,.32);
        if(h>.45&&h<.62)shirt=float3(.077,.125,.209);
        if(length(st-float2(0,.22))<.173)shirt=float3(.54,.32,.19);
        c=abs(st.x)<.39?shirt:float3(.11,.12,.14);
    }
    if(o.kind==13 && abs(p.x)<16.1) return float3(.48,.43,.38);
    if(o.kind==13)c=y>12.01?float3(.055,.072,.089):float3(.036,.039,.043);
    float blur=saturate(fwidth(z)*.4+(u.x==4?.41:0.));
    return mix(c,float3(.139,.134,.144),blur)*.48;
}

float3 car(Surface o,float4 u,float3 view,texture2d<float> visor){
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
        float2 yz=l.yz-float2(.36,l.z>0?1.745:-1.805);
        float rad=length(yz);
        float angle=atan2(yz.y,yz.x)-travel(u)/.36;
        float grain=hash(floor(float2(l.x*310.,angle*16.)));
        c=float3(.046,.048,.053)*(.69+.57*grain);
        if(rad<.23){
            c=float3(.035+.006*cos(13.*angle)+.009*cos(185.*rad));
            if(rad>.213||rad<.059)c=float3(.22,.23,.24);
        }
        if(abs(rad-.283)<.006)c=float3(.83,.46,.046);
        if(abs(rad-.295)<.002)c=float3(.46,.29,.12);
    }
    if(o.kind==3){
        if(u.x==3&&u.y<u.z){
            // Only the fictional driver's eyes are sampled on the curved visor.
            constexpr sampler linearFilter(coord::normalized,filter::linear,address::clamp_to_edge);
            float2 uv=clamp(float2(.234-l.x*1.93,.746-(l.y-.893)*3.86),float2(.004,.504),float2(.49,.995));
            float3 face=visor.sample(linearFilter,uv).rgb;
            float edge=smoothstep(.096,.126,abs(l.x));
            float highlight=powr(saturate(dot(reflection,sun)),54.);
            return mix(face*1.22,float3(.012),edge)+sky(reflection)*.009+highlight*.16;
        }
        return sky(reflection)*.18;
    }
    if(o.kind==16){
        float2 weave=l.xz*142.;
        float fibre=sin(weave.x+weave.y)*sin(weave.x-weave.y);
        float visible=1.-saturate(length(fwidth(weave))*.24);
        return (float3(.025,.028,.031)+.005*fibre*visible)
               *(0.40+0.68*saturate(dot(n,sun)))+sky(reflection)*.018;
    }
    if(o.kind==17) return sky(reflection)*.29+float3(.028,.033,.039);
    if(o.kind==5){
        float2 uv=fract(l.xy*float2(42,112));
        return uv.x<.75&&uv.y<.63 ? float3(.13,.41,.42):float3(.008);
    }
    if(o.kind==6||o.kind==7)return c*1.9;
    float diffuse=max(0.,dot(n,sun));
    float3 shine=sky(reflection);
    if(reflection.y<0)shine=float3(.061,.065,.076);
    float gloss=o.kind==2?.027:.13;
    float fresnel=powr(1.-saturate(dot(view,n)),4.);
    float ao=smoothstep(-.15,.53,o.p.y);
    float3 light=float3(.24,.292,.355)*(.53+.45*n.y)+float3(1.95,1.38,.83)*diffuse;
    return (c*light+shine*(gloss+.25*fresnel)+float3(2.,1.7,1.1)*powr(saturate(dot(reflection,sun)),80.))*mix(.42,1.,ao);
}

fragment float4 shadeRace(Surface o [[stage_in]],texture2d<float> visor [[texture(0)]],constant float4& u [[buffer(1)]]) {
    float3 v=normalize(o.eye-o.p);
    float3 c;
    if(o.id==4) {
        float3 d=normalize(o.p);
        c=sky(d);
        float a=atan2(d.x,d.z);
        float tree=.026+.014*sin(a*22.)+.011*sin(59.*a)+.004*sin(204.*a)+hash(floor(d.xz*410.))*.003;
        if(d.y<tree && abs(d.x)>.046)c=mix(float3(.062,.076,.065),float3(.22,.225,.146),smoothstep(.0,.062,d.y));
    }
    else{
        if(o.id>0)c=car(o,u,v,visor);
        else if(o.kind==14)c=float3(13.,3.8,.18);
        else if(o.kind==10)c=road(o.p,u);
        else c=venue(o,u);
        c=mix(c,float3(.55,.53,.49),1.-exp(-distance(o.eye,o.p)*.00114));
    }
    float2 screen=float2(dot(-v,normalize(cross(float3(0,1,0),normalize(camera(u).target-o.eye)))),v.y);
    float vignette=1.-.38*saturate(dot(screen,screen)*1.6);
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
