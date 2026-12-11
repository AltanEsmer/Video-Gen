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
        case 1: return white?float2(1.75+0.55*sin(t),24-3.1*t):float2(-2.36,37-4.6*t);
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
            r={float3(-1.11-.052*t,.255+.035*t,.81-.042*t),
                float3(-.77+.023*t,.321+.009*t,1.72),1.70-.051*t};
            break;
        case 1:
            r={float3(0.06,1.038,-0.06),float3(-0.05,0.075,7.85),1.69+0.079*t};
            break;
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
            float bumps=u.x==0 ? .0013*sin(u.y*73.)+.0011*sin(u.y*117.) : 0.;
            float compression=.009+bumps+load*(q.x<0 ? .018 : .005);
            float contact=1.-smoothstep(.013,.113,q.y);
            q.x+=sign(q.x)*compression*.43*contact;
            q.y=max(.0015,q.y-compression);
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
    if(o.kind==5){
        float2 uv=fract(l.xy*float2(42,112));
        return uv.x<.75&&uv.y<.63 ? float3(.13,.41,.42):float3(.008);
    }
    if(o.kind==6||o.kind==7)return c*1.9;
    float diffuse=max(0.,dot(n,sun));
    float3 shine=sky(reflection);
    if(reflection.y<0)shine=float3(.061,.065,.076);
    float gloss=.13;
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
