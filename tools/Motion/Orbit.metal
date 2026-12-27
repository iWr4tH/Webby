#include <metal_stdlib>
using namespace metal;

// Orbital dawn. Coordinates in screen heights, positive y points north.
constant float tau = 6.28318530718f;
float2 turn(float2 v, float a) {
    float c = cos(a), s = sin(a);
    return float2(c*v.x-s*v.y,s*v.x+c*v.y);
}
float sq(float v){return v*v;}
float sat(float x){return clamp(x,0.f,1.f);}
float bell(float x){return exp(-x*x);}
uint mixU(uint h) {
    h = (h ^ (h >> 16u)) * 0x7feb352du;
    h = (h ^ (h >> 15u)) * 0x846ca68bu;
    return h ^ (h >> 16u);
}
float hash(uint h) {return float(mixU(h)) * 2.32830643654e-10f;}
uint key(float2 p){return uint(int(p.x))*0x7395a991u+uint(int(p.y))*0x3e2dff2bu;}
float n2(float2 p) {
    float2 v = floor(p), f = p-v;
    f = f*f*(3.f-2.f*f);
    uint k = key(v), t = k+0x3e2dff2bu;
    return mix(mix(hash(k),hash(k+0x7395a991u),f.x),mix(hash(t),hash(t+0x7395a991u),f.x),f.y);
}
float fb(float2 p, int count = 5) {
    float sum=0.f,a=.5f;
    for(int i=0;i<count;i++){
        sum += a*n2(p);
        p = float2(p.x*1.60f-p.y*1.25f,p.y*1.60f+p.x*1.25f)+5.4f;
        a *= .53f;
    }
    return sum;
}
float3 stars(float2 p, float freq, float brightness, float t, float pix) {
    p = p*freq + 12.51f;
    float2 f=fract(p);
    uint k = key(floor(p));
    float v=hash(k);
    float2 d=(f-.12f-.76f*float2(hash(k+1),hash(k+2)))/freq;
    // Feather diffraction spikes inside each cell without clipping the star itself.
    float2 edge=min(f,1.f-f);
    float clip=smoothstep(.0f,.115f,min(edge.x,edge.y));
    float r=length(d);
    float s=.00022f+.00058f*pow(v,21.f);
    float aa=sqrt(s*s+pix*pix*.21f);
    float core=bell(r/aa)*s*s/(aa*aa);
    float halo=.04f*bell(r/(5.f*s))+.01f*bell(r/(12.f*s));
    float shine = pow(hash(k+6),4.f)*pow(v,5.f)*.16f*(bell(d.x/.00045f)*bell(d.y/.0045f)+bell(d.y/.00045f)*bell(d.x/.0045f));
    float flicker=.93f+.16f*sin(t*(1.f+floor(hash(k+4)*3.f))+hash(k+3)*tau);
    return brightness*mix(float3(.37f,.65f,1.f),float3(1.f,.71f,.45f),hash(k+5))
        *(1.36f*core+(.66f*halo+shine)*clip)*v*v*v*v*flicker;
}
// Fold narrow ridges along the moving dust lanes. Use the same loop
// coordinates as the broad clouds so the fine texture travels with them.
float wisps(float2 uv, float curl, float2 flow) {
    float2 grain = uv*float2(17.f,31.f) + float2(5.f,11.f)*curl + .18f*flow;
    float ridge = abs(fb(grain,4)-.51f);
    return .64f*exp(-ridge*16.f) + .36f*fb(grain*2.4f,3) - .35f;
}
float3 cosmos(float2 p, float t, float pix) {
    float2 q=turn(p,-.31f);
    float2 w=float2(sin(t),cos(t));
    float2 dust=q*float2(3.f,6.f)+3.1f;
    float2 flow=float2(fb(dust+.12f*w,5),fb(dust+17.f+.1f*w,5));
    float g=fb(dust+flow*2.1f-.08f*w,8);
    float cloud=fb(dust*3.f+flow*3.f+.08f*w,6);
    float milky=bell((q.y+.06f+(g-.5f)*.45f)/.26f);
    float f=pow(sat(1.41f*(g-.23f)),3.f)*(.65f+1.3f*cloud);
    float3 sky = float3(.001,.0016,.003);
    float3 glow = mix(float3(.014,.076,.151),float3(.21,.080,.015),sat(.48f-1.55f*q.x+.6f*(cloud-.5f)));
    sky += glow*(.74f*f+.025f)*(.025f+milky)+float3(.003,.007,.016)*f;
    sky *= 1.f+.63f*wisps(dust,g,w)*milky;
    sky += stars(p,25.f,1.74f,t,pix)+stars(p,64.f,.41f,t,pix);
    sky += stars(p,122.f,.16f,t,pix)*milky*(.45f+f);
    return sky;
}
float3 fire(float2 u,float dist,float2 sun,float t) {
    float h=max(0.f,dist);
    float a=sat(.5f+.5f*dot(u,sun));
    float2 w=float2(cos(t),sin(t));
    float2 q=u*(4.f-2.1f*h);
    float loop=fb(q+.31f*w,4);
    float2 j=turn(u,2.5f*(loop-.51f)*h*h + .008f*sin(42.f*h+10.f*loop+t)*min(1.f,h*6.f));
    float churn=fb(j*float2(12.f,24.f)-2.1f*h+.22f*w,4);
    float serration=fb(j*(41.f-.45f*h)+w*.42f+11.1f,5);
    float plumes=fb(j*12.f+(loop-.5f)*1.6f+.51f*w,5);
    float corona=(.024f+.976f*pow(a,5.8f))*(.085f+1.77f*plumes*plumes);
    float haze=exp(-h*(14.f+11.f*serration));
    float3 light=float3(1.f,.28f,.048f);
    float3 c=light*corona*(.49f+1.71f*sq(serration)+.48f*loop+.48f*churn)*haze;
    float ray=pow(sat(serration*1.12f),4.f);
    c += float3(1.f,.57f,.25f)*corona*(.02f+.58f*ray)*exp(-h*9.8f);
    float jet=fb(j*77.f-.5f*w-j*h*20.f,5);
    float border=exp(-h*(90.f+310.f*sq(1.3f-jet)));
    c+=float3(1.f,.31f,.064f)*(.1f+1.65f*pow(a,2.f))*border*(.3f+1.4f*jet+ray*2.f);
    float curls=fb(u*float2(48.f,57.f)+h*145.f+loop*4.f-.29f*w,5);
    float magma=fb(u*float2(75.f,65.f)+h*210.f-.78f*w+4.f*curls,4);
    float filaments=exp(-h*(36.f+205.f*sq(1.05f-curls)));
    c+=float3(1.f,.182f,.016f)*(.017f+.81f*pow(a,2.4f))*filaments*4.f*sq(magma);
    return c;
}
float3 ringSample(float2 p,float3 color,float2 sun,float t,float pix) {
    float2 q=turn(p,-.233f);
    float2 flat=float2(q.x,q.y/.214f);
    float r=length(flat);
    if(r<.396f||r>.987f||(q.y>0.f&&length(p)<.307f))return color;
    float2 u = flat/r;
    float angle = atan2(flat.y,flat.x);
    float2 w=turn(u,-t);
    float strength = smoothstep(.406f,.49f,r)*(1.f-smoothstep(.73f,.91f,r));
    float layers=.55f*n2(float2(r*130.f,10.f))+.45f*n2(float2(r*49.f,1.f));
    float strands=.25f+.75f*n2(float2(r*510.f,4.f));
    float coarse=fb(float2(r*310.f,3.f*u.y)+w*.23f,3);
    float breakup= n2(float2(r*140.f,44.f*angle)+float2(sin(t),cos(t))*.41f);
    float opacity= strength*(.22f+.8f*layers)*(1.f-.96f*bell((r-.635f)/.015f))*(1.f-.88f*bell((r-.55f)/.006f));
    opacity*= .41f+.61f*strands+.32f*breakup;
    opacity+= .11f*bell((r-.419f)/.003f)+.13f*bell((r-.846f)/.005f)+.04f*bell((r-.953f)/.002f);
    opacity*=.6f+.7f*coarse;
    float lighting=smoothstep(-.13f,.21f,dot(p,sun))+.071f;
    float shadow=1.f-.43f*smoothstep(.07f,.29f,q.x)*(1.f-smoothstep(.177f,.39f,abs(q.y)));
    float3 stone=mix(float3(.23f,.33f,.57f),float3(.97f,.52f,.194f),smoothstep(-.18f,.37f,dot(p,sun)));
    stone*= lighting* (.12f+.52f*layers+.44f*strands);
    stone*=shadow*mix(float3(.94,.79,.57),float3(.77,1.05,1.32),smoothstep(.54f,.72f,r));
    float streak=sin(238.f*angle+14.f*r+10.f*breakup-t*4.f);
    stone+=float3(.26f,.17f,.08f)*max(0.f,streak)*coarse*lighting;
    float spark = pow(sat(1.03f*n2(float2(499.f*r,191.f*angle-1.7f*sin(t)))),10.f);
    stone += float3(.68,.54,.31)*spark*(.07f+.82f*lighting);
    return mix(color,stone,sat(opacity));
}
float3 rings(float2 p,float3 color,float2 sun,float t,float pix) {
    float2 q=turn(p,-.233f);
    float r=length(q/float2(1.f,.214f));
    if(r<.39f||r>.992f||(q.y>0.f&&length(p)<.305f))return color;
    float3 c=float3(0.f);
    for(int i=0;i<5;i++){
        float2 off=float2(fract(float(i)*.4f)-.4f,(float(i)-2.f)*.20f)*pix;
        c+=ringSample(p+off,color,sun,t,pix);
    }
    return c*.20f;
}
float3 moon(float2 p,float2 sun,float3 color,float radius,float pix){
    float r=length(p)/radius;
    if(r>1.5f)return color;
    float2 uv=p/radius;
    float z=sqrt(sat(1.f-r*r));
    float light=sat(dot(uv,sun)-z*1.87f);
    float rock=fb(uv*5.f,4);
    float terrain=fb(uv*16.f+2.f*rock,3);
    float diff=light*(.21f+.88f*rock+.44f*terrain);
    float3 c=float3(.0014,.0021,.004)*(1.f+rock*.41f)+float3(.024,.064,.14)*pow(r,5.f)*.079f;
    c+=float3(1.f,.49f,.16f)*diff;
    float relief=fb(uv*36.f+terrain*2.f,3)-.47f;
    c*=1.f+.82f*relief+.58f*(terrain-.5f);
    float3 halo = float3(.52f,.26f,.087f)*exp(-abs(r-1.f)*32.f)*sat(dot(uv,sun));
    return mix(c,color,smoothstep(-pix,pix,(r-1.f)*radius))+halo;
}
float3 motes(float2 p, float t, float pix, float zoom) {
    float2 grid=p*zoom;
    float2 shift=float2(.76f*sin(t),.21f*cos(t)+.24f*sin(t));
    grid+=shift;
    float2 f=fract(grid);
    uint k = key(floor(grid));
    float rate=2.f+floor(hash(k+38)*4.f);
    float jitter=sin(t*rate+hash(k+16)*tau);
    float2 delta=(f-.09f-.82f*float2(hash(k+1),hash(k+2)))/zoom;
    float r=length(delta);
    float b=hash(k);
    float s = .00021f+pow(b,8.f)*.0015f;
    float blur = sqrt(s*s+.27f*pix*pix);
    float edge=bell(r/blur)*s*s/(blur*blur)+.031f*bell(r/(5.f*blur));
    float sheen=pow(b,6.f)*(.08f+.7f*pow(.5f+.5f*jitter,3.f));
    return edge*sheen*float3(.86f,.52f,.18f);
}
// Bright knots of young stars near the dust lanes.
float3 beacon(float2 p, float3 tint, float t) {
    float r = length(p);
    float glow = 3.8f*exp(-r*600.f)+.26f*exp(-r*63.f)+.08f*exp(-r*11.f);
    float crosshair = bell(p.y/.00068f)*exp(-abs(p.x)*28.f)+bell(p.x/.00061f)*exp(-abs(p.y)*56.f);
    return tint*(glow+.38f*crosshair)*(.99f+.14f*sin(t));
}
// The outer arms of the nebula fold back towards the horizon, so both the
// wide vertical crop and a closer horizontal crop retain their focal points.
float3 wings(float2 p,float3 sky,float t,float pix) {
    float x=abs(p.x);
    if(x<.54f)return sky;
    bool west=p.x<0.f;
    float2 flow=float2(sin(t),cos(t));
    float across=smoothstep(.54f,1.21f,x);
    float2 q=float2(p.x,p.y-.21f*sin(3.52f*p.x-.53f));
    float2 uv=q*float2(2.2f,4.2f)+float2(7.f,4.f);
    float2 curl=float2(fb(uv-.048f*flow),fb(uv*1.1f+5.f+.061f*flow));
    float smear=fb(uv+curl*2.81f-.06f*flow,7);
    float turbulence=fb(uv*5.2f+curl*5.14f+3.2f*smear+.071f*flow,7);
    float lane=q.y+.32f*(smear-.5f)+.094f*(turbulence-.5f);
    float body=bell(lane/.224f);
    float filament=bell((lane-.041f)/.036f);
    float dust=bell((lane+.032f)/.048f)*sat(2.8f*(turbulence-.22f));
    float3 glow=west?float3(.236,.062,.013):float3(.012,.106,.261);
    float3 light=west?float3(.79,.31,.081):float3(.055,.432,.63);
    float knots=pow(sat(1.8f*smear+.88f*turbulence-.87f),3.f);
    float lobe=bell((x-1.39f)/.43f);
    sky+=across*(glow*(.11f+knots)*(body+.14f)+light*(filament*.41f+body*.58f)*lobe*knots);
    float threads=wisps(uv+curl*1.7f,turbulence,flow);
    sky*=1.f+across*body*(.88f*threads+.42f*(turbulence-.51f));
    sky+=stars(p+3.13f,164.f,.61f,t,pix)*across*body*(.34f+2.4f*knots);
    sky*=1.f-.75f*dust*across;
    if(west) {
        sky+=beacon(p-float2(-1.13f,.071f),float3(.99,.54,.23),t);
        sky+=.42f*beacon(p-float2(-1.52f,.279f),float3(.62,.77,.98),t+1.9f);
        sky=moon(p-float2(-1.375f,-.072f)-.012f*flow,normalize(float2(1.f,.38f)),sky,.096f,pix);
        sky=moon(p-float2(-1.533f,-.136f)-.017f*flow,normalize(float2(1.f,.35f)),sky,.022f,pix);
    } else {
        sky+=beacon(p-float2(1.31f,-.147f),float3(.52,.81,1.f),t+2.f);
        sky+=.28f*beacon(p-float2(1.354f,-.128f),float3(.71,.93,1.f),t);
        sky+=.49f*beacon(p-float2(1.624f,-.257f),float3(.85,.49,.21),t);
        float2 comet=turn(p-float2(1.185f,.095f)-.039f*float2(sin(t),.52f*sin(t)+.24f*cos(t)),-.44f);
        float tail=max(comet.x,0.f);
        float billow=n2(float2(28.f*tail+cos(t),130.f*comet.y+.6f*sin(t)));
        float gas=bell((comet.y+.12f*tail*tail)/(.002f+.069f*tail));
        float ice=bell((comet.y-.014f*tail)/(.0014f+.016f*tail));
        sky+=float3(.285,.75,1.f)*(.19f*gas+.53f*ice)*(.38f+.65f*billow)*exp(-tail*9.2f)*smoothstep(-.003f,0.f,comet.x);
        sky+=float3(.52,.83,.98)*(3.1f*exp(-length(comet)*500.f)+.08f*exp(-length(comet)*56.f));
    }
    return sky;
}
kernel void render(device uchar4 *out [[buffer(0)]], constant float4 &params [[buffer(1)]], uint2 gid [[thread_position_in_grid]]) {
    uint width=uint(params.x),height=uint(params.y);
    if(gid.x>=width||gid.y>=height) return;
    float pix=1.f/params.y;
    float2 p=((float2(gid)+.5f)-.5f*params.xy)*float2(pix,-pix);
    float t=tau*fract(params.z);
    float2 w=float2(sin(t),cos(t));
    float2 pos=p-float2(.074f,.006f)-.004f*w;
    float r=length(pos);
    float2 u=pos/max(r,1e-7f);
    float R=.307f;
    float d=r-R;
    float2 sun=turn(float2(0.f,1.f),.70f+.102f*sin(t));
    float a=sat(.5f+.5f*dot(u,sun));
    // Occlusion by the gas giant. The sun slips along its limb during the loop.
    bool wide=params.x/params.y>2.3f;
    float3 color=cosmos(p,t,pix)+fire(u,d,sun,t);
    if(wide)color=wings(p,color,t,pix);
    float z=sqrt(sat(1.f-sq(r/R)));
    float2 tex=u*asin(sat(r/R));
    float2 q=turn(tex,.34f)*float2(3.1f,6.5f);
    float f=fb(q+.034f*w,6);
    float g=fb(q*2.f+f*3.1f+.051f*w,7);
    float3 night=float3(.00036f,.00084f,.0022f);
    float3 icy=float3(.026f,.069f,.137f)*(.15f+f+g*g*2.2f)*pow(1.f-z,1.85f)*(1.15f-.92f*a);
    float3 rim=float3(.59f,.156f,.021f)*(.13f+g*g*1.8f)*pow(1.f-z,6.4f)*pow(a,3.f);
    float3 planet = night+(icy+rim)*(1.f+.54f*wisps(q,g,w));
    color=mix(planet,color,smoothstep(-.65f*pix,.65f*pix,d));
    color += mix(float3(.18f,.39f,.55f),float3(1.f,.42f,.11f),sat(a*1.18f))
             *(.11f+2.8f*pow(a,2.9f))*exp(-abs(d)*857.f);
    color=rings(pos,color,sun,t,pix);
    float2 focus=pos-sun*(R+.001f+.002f*cos(t));
    float h=length(focus);
    float bright=1.f+.19f*cos(t)+.08f*cos(3.f*t);
    float3 gold=float3(1.f,.388f,.11f);
    color += gold*bright*(.096f*exp(-h*9.55f)+1.86f*exp(-h*32.f)+12.5f*exp(-h*120.f));
    float2 streak=turn(focus,.023f);
    color += float3(1.f,.63f,.32f)*bright*(.21f*bell(streak.y/.0015f)*exp(-abs(streak.x)*8.f)+.059f*bell(streak.y/.007f)*exp(-abs(streak.x)*4.1f));
    color = moon(pos-float2(.406f,-.227f)-.011f*w,normalize(sun*R-float2(.406f,-.227f)),color,.039f,pix);
    color = moon(pos-float2(-.499f,.102f)-.008f*w,normalize(sun*R-float2(-.499f,.102f)),color,.017f,pix);
    color+=motes(p,t,pix,12.f)*.81f;
    color+=motes(p,t+.9f,pix,7.f)*.64f;
    float2 vignette=wide?float2(p.x*1.76f*params.y/params.x,p.y):p;
    color *= 1.05f-.53f*dot(vignette,vignette);
    color = pow(1.f-exp(-color*1.55f),float3(.487f));
    color += (hash(key(float2(gid)))-.5f)*.007f;
    out[gid.y*width+gid.x]=uchar4(float4(clamp(color,0.f,1.f)*255.f+.5f,255.f));
}
