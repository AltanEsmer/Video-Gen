#include <metal_stdlib>
using namespace metal;

float rand2(float2 p) {
    float3 h = fract(float3(p.xyx) * float3(.1031,.1030,.0973));
    h += dot(h,h.yzx + 33.33);
    return fract((h.x+h.y)*h.z);
}

float noise(float2 p) {
    float2 i = floor(p), f = fract(p);
    f = f*f*(3-2*f);
    return mix(mix(rand2(i), rand2(i+float2(1,0)),f.x),
               mix(rand2(i+float2(0,1)),rand2(i+1),f.x),f.y);
}

float2 octave(float2 p) { return float2(.8*p.x-.6*p.y,.6*p.x+.8*p.y)*2.09+3.1; }
float fbm(float2 p) {
    float n=0, amplitude=.52;
    for(int i=0;i<6;i++) { n+=noise(p)*amplitude; p=octave(p); amplitude*=.49; }
    return n;
}

// Coordinates in km. A chain of asymmetric horns surrounds a flooded glacial valley.
float horn(float2 p, float x, float z, float h, float slope) {
    float2 d = p-float2(x,z);
    return h - slope*(length(d)*.8+.2*abs(d.x)) - .11*d.x;
}

kernel void relief(texture2d<float,access::write> terrain [[texture(0)]],
                   uint2 id [[thread_position_in_grid]]) {
    float2 p = (float2(id)+.5)*16.f/terrain.get_width()-float2(8,0);
    float2 q = p + .34*(float2(fbm(p*1.6),fbm(p*1.7+45))-.5);
    float mass = horn(q,-1.89,7.8,2.27,.99);
    mass=max(mass,horn(q,-3.15,8.35,1.82,.86));
    mass=max(mass,horn(q,-.98,8.22,1.32,1.04));
    mass=max(mass,horn(q,3.8,9.3,2.19,.88));
    mass=max(mass,horn(q,2.56,10.48,1.59,1.14));
    mass=max(mass,horn(q,-3.42,4.2,1.28,.68));
    mass=max(mass,horn(q,3.46,4.9,1.08,.61));
    mass=max(mass,horn(q,2.1,3.21,.38,.54));
    mass=max(mass,horn(q,-1.89,2.62,.31,.52));
    mass=max(mass,.91-abs(q.y-13.35)*.59+.69*(noise(p*1.3)-.5));
    float2 uv = q*float2(2.16,1.08);
    float ridges=0, weight=1, scale=.52;
    for(int i=0;i<8;i++) {
        float r=1-abs(2*noise(uv)-1);
        ridges+=(r*r-.45)*weight*scale;
        weight=clamp(r*1.45,.29,1.f);
        uv=octave(uv);
        scale*=.46;
    }
    float h = mass + ridges*mix(.22,.69,smoothstep(-.1,1.2,mass));
    // Broken tree line on the low shores.
    h+=.028*rand2(float2(id))*(1-smoothstep(.22,.47,h));
    terrain.write(float4(h),id);
}

constexpr sampler linearMap(coord::normalized, address::clamp_to_edge, filter::linear);
float heightAt(texture2d<float> terrain, float2 p) {
    return terrain.sample(linearMap,(p+float2(8,0))/16.f,level(0)).r;
}

float3 sky(float3 ray, float3 sun, float t) {
    float a=length(ray-sun);
    float y=max(0.f,ray.y);
    float3 col=mix(float3(1,.51,.28),float3(.12,.27,.43),smoothstep(.015,.39,y));
    col=mix(col,float3(1,.8,.54),.65*exp(-5*a));
    float2 uv=ray.xz/(y+.04)*float2(.58,1.9)+float2(.24*t,28);
    float vapor=fbm(uv+fbm(uv*.5)*.8);
    float cover=smoothstep(.47,.78,vapor)*smoothstep(.04,.2,y);
    col=mix(col,mix(float3(1,.64,.41),float3(.27,.29,.41),smoothstep(.49,.74,vapor)),cover*.84);
    col*=.67+.33*t;
    col+=float3(1,.64,.28)*(.32*exp(-6*a)+.45*exp(-34*a));
    col+=float3(1,.93,.72)*1.3*(1-smoothstep(.016,.0173,a));
    return col;
}

// March the view ray conservatively near the surface, then refine the first crossing.
float trace(texture2d<float> terrain, float3 eye, float3 ray, float growth, float limit) {
    float d=.012, previous=0;
    for(int i=0;i<250 && d<limit;i++) {
        float3 p=eye+ray*d;
        float delta=p.y-heightAt(terrain,p.xz)*growth;
        if(delta<0) {
            for(int j=0;j<4;j++) {
                float mid=(d+previous)*.5;
                float3 test=eye+ray*mid;
                if(test.y<heightAt(terrain,test.xz)*growth) d=mid; else previous=mid;
            }
            return d;
        }
        previous=d;
        d+=clamp(delta*.245,.003,.21);
    }
    return 100.f;
}

float3 lightRock(texture2d<float> terrain,float3 p,float3 sun,float d,float t,uint look) {
    float e=.008;
    float2 a=p.xz;
    float dx=heightAt(terrain,a-float2(e,0))-heightAt(terrain,a+float2(e,0));
    float dz=heightAt(terrain,a-float2(0,e))-heightAt(terrain,a+float2(0,e));
    float3 n=normalize(float3(dx,2*e,dz));
    float grit=fbm(a*92);
    float snow=smoothstep(.87,1.31,p.y+.48*(grit-.5))*smoothstep(.05,.61,n.y+.55*(grit-.5));
    float light=max(0.f,dot(n,sun));
    float shadow=1;
    for(float s=.012;s<3.2;s=s*1.24+.009) {
        float gap=p.y+s*sun.y-heightAt(terrain,a+s*sun.xz);
        shadow=min(shadow,saturate(gap*19/s+.15));
    }
    float3 cool=mix(float3(.063,.093,.149),float3(.49,.61,.76),snow);
    float3 warm=mix(float3(.94,.48,.22),float3(1.4,.91,.58),snow);
    float3 rock=cool*(.4+.68*n.y+.36*grit)+warm*light*(.28+.72*shadow)*(.55+t*.65);
    rock+=float3(1,.41,.13)*smoothstep(1.17,2.4,p.y)*(.54+.45*light)*(.26+.74*snow);
    float air=1-exp(-max(0.f,d-2)*(.032+.113*exp(-p.y*2)));
    float3 haze=mix(float3(.39,.46,.59),float3(1,.59,.31),exp(-p.y*1.45));
    float mist=exp(-p.y*9)*smoothstep(3.f,10.f,d)*fbm(a*float2(1.5,4)+t*.47);
    rock=mix(rock,haze,air)+mist*float3(.6,.4,.32);
    if(look==1) {
        float line=abs(fract(p.y*14)-.5);
        float mesh=abs(fract(p.x*8)-.5);
        float glow=1-smoothstep(.015,.096,line);
        return float3(.017,.065,.114)+float3(.41,.96,1)*(.13*n.y+.59*glow+.17*(1-smoothstep(0.f,.04,mesh)));
    }
    return rock;
}

kernel void expose(texture2d<float> terrain [[texture(0)]],
                   device uchar4 *pixels [[buffer(0)]],constant float4 &camera [[buffer(1)]],
                   constant uint &look [[buffer(2)]],uint2 id [[thread_position_in_grid]]) {
    float t=camera.z, growth=camera.w;
    float2 uv=(float2(id)+.5)/camera.xy;
    float3 eye=float3(-.2+.34*t,.175-.065*t,.18+.85*t);
    float3 ray=normalize(float3((uv.x-.5)*1.28,.424-.72*uv.y,1));
    float3 sun=normalize(float3(.093+.069*t,.026+.16*t,1));
    float toLake=ray.y<0 ? -eye.y/ray.y : 100;
    float d=trace(terrain,eye,ray,growth,min(toLake,14.9f));
    bool lake=d>50 && toLake<14.9;
    if(lake) {
        float3 point=eye+ray*toLake;
        float2 w=point.xz*float2(18,122) + float2(0,-95*t);
        float ripple=fbm(w+float2(1,-13)*t)+.4*noise(w*2.7+t*9)-.71;
        ray.y = max(.001f,abs(ray.y)+ripple*.114);
        ray.x += .026*(noise(w*.67-t*2)-.5);
        ray=normalize(ray);
        eye=point;
        d=trace(terrain,eye,ray,growth,15.5-point.z);
    }
    float3 col;
    if(d<50) {
        col=lightRock(terrain,eye+d*ray,sun,lake ? d+toLake : d,t,look);
    } else {
        col=sky(ray,sun,t);
        if(look==1) col=float3(.012,.036,.088)+float3(.05,.18,.27)*exp(-6*max(0.f,ray.y));
    }
    float radius=length(ray-sun);
    if(look!=1) col+=float3(1,.48,.16)*(.21*exp(-6*radius)+.47*exp(-27*radius))*(.43+.57*t);
    if(lake) {
        col=col*float3(.72,.81,.9)+float3(.008,.025,.04);
        if(look==1) col*=.52;
        if(look!=1) col+=float3(1,.63,.24)*.39*exp(-46*abs(ray.x-sun.x)-6*radius);
    }
    if(look==2) {
        float l=dot(col,float3(.3,.55,.15));
        col=mix(float3(.045,.054,.072),float3(.99,.95,.85),smoothstep(.03,.85,l));
        if(radius<.018 && d>50) col=float3(.77,.15,.035);
    }
    col*=1-.42*dot(uv-.5,uv-.5);
    col+=.012*(rand2(float2(id))-.5);
    pixels[id.y*uint(camera.x)+id.x]=uchar4(uchar3(saturate(col)*255),255);
}
