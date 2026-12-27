#include <metal_stdlib>
using namespace metal;
constant float tau = 6.28318530718;
float sq(float x) {return x*x;}
uint hashU(uint x) {x ^= x>>16; x*=0x7feb352du; x^=x>>15; x*=0x846ca68bu;return x^(x>>16);}
float rand2(float2 p){ int2 k=int2(p);return float(hashU(as_type<uint>(k.x)*392951u+as_type<uint>(k.y)*132373u))*(1./4294967296.);}
float noise(float2 p){
    float2 id=floor(p), f=fract(p); f=f*f*(3.-2.*f);
    return mix(mix(rand2(id),rand2(id+float2(1,0)),f.x),mix(rand2(id+float2(0,1)),rand2(id+1.),f.x),f.y);
}
float2 rot(float2 p){return float2(.8*p.x+.6*p.y,-.6*p.x+.8*p.y);}
float fb(float2 p,int n=6){
    float v=0.,a=.5;
    for(int i=0;i<n;i++){v+=a*(noise(p)-.5); p=rot(p)*2.08+7.14; a*=.52;}
    return v;
}
float mountain(float2 p) {
    float x=p.x,z=p.y;
    float peaks=max(max(.202-.69*abs(x+.46)-abs(z-.36)*.56, .304-1.05*abs(x+.694)-abs(z-.33)*.61),
                    max(.238-.68*abs(x-.51)-abs(z-.42)*.8, .348-.9*abs(x-.85)-abs(z-.33)*.65));
    // Further ranges come into view on the outer monitors.
    float wings=max(
        max(.273-.62*abs(x+1.36)-abs(z-.45)*.67, .214-.73*abs(x+1.52)-abs(z-.31)*.68),
        max(.328-.71*abs(x-1.72)-abs(z-.41)*.59, .24-.61*abs(x-1.48)-abs(z-.48)*.61));
    peaks=max(peaks,wings);
    float base=.042 + .111*min(abs(x),.93) - abs(z-.61)*.34;
    float v=max(peaks,base);
    float a=.059;
    float2 q=(p+1.32)*11.8;
    for(int i=0;i<8;i++){
        v+=a*(.45-abs(noise(q)*2.-1.));
        q=rot(q)*2.07+2.1;
        a*=.472;
    }
    return v;
}
float3 terrain(float2 p,float t) {
    float x=p.x,y=p.y;
    float3 air=float3(.22,.43,.59)*(.65+.35*exp(-sq((x+.11)*3.)));
    float ridge=.067+.042*min(abs(x),.94)+.13*fb(float2(x*7.,.4),9)+.04*fb(float2(x*19.,.6));
    float3 land=mix(air*.53,air*.98,exp(-y*44.));
    if(y>ridge) land=float3(-1.);
    if(y>.40) return land;
    for(int j=0;j<130;j++){
        float z=-.32+float(j)*.008;
        float2 q=float2(x,z);
        float h=mountain(q);
        if(h<y)continue;
        for(int k=0;k<6;k++){
            q.y-=.008*exp2(-float(k+1))*(mountain(q)>y?1.:-1.);
        }
        float d=.00088;
        float2 dx=float2(d,0);
        float3 norm=normalize(float3(mountain(q-dx)-mountain(q+dx),d*2.,mountain(q-dx.yx)-mountain(q+dx.yx)));
        float light=max(0.,dot(norm,normalize(float3(-.86,.54,.1))));
        float snow=smoothstep(.32,.85,norm.y+fb(q*26.)*.7 + (y-.085)*3.2);
        float3 col=mix(float3(.029,.072,.139),float3(.14,.275,.39),light);
        col+=snow*mix(float3(.12,.20,.30),float3(.51,.65,.725),light);
        // Keep rock strata fixed to the slope, including in reflections.
        float strata=noise(q*float2(380.,160.)+y*220.);
        col*=.72+.23*strata+.18*noise(q*950.);
        float fog=saturate(.12+max(0.,z)*.62+.45*exp(-y*48.));
        land=mix(col,air,fog);
        break;
    }
    return land;
}
float3 sky(float2 p,float t) {
    float x=p.x,y=p.y;
    float3 c=mix(float3(.009,.022,.084),float3(.095,.205,.382),exp(-y*3.4));
    c+=float3(.39,.47,.50)*exp(-y*10.)*(.5+.5*exp(-sq((x+.1)*2.7)));
    float2 v=p*float2(2.,4.)+1.4;
    float clouds=fb(v+fb(v*1.8,4)*.86,8);
    c+=float3(.105,.132,.24)*(.18+clouds)*(.4+.6*smoothstep(.2,.68,y));
    c+=float3(.12,.05,.11)*exp(-sq((x-y*1.2+.49)*3.))*smoothstep(-.4,.3,clouds);
    for(int k=0;k<3;k++){
        float cell=22.+float(k*k)*25.;
        float2 id=floor(p*cell);
        float2 d=(fract(p*cell)-.18-.64*float2(rand2(id+11.),rand2(id-3.)))/cell;
        float r=length(d)*1550.;
        float h=rand2(id+82.);
        float a=pow(h,12.)*(1.-float(k)*.28);
        a*=1.2*(.88+.12*sin(t*(2.+floor(4.*h))+id.x*12.));
        c+=mix(float3(.53,.77,1.),float3(1.,.9,.70),rand2(id-7.))*a*(exp(-r*r*.87)+.12*exp(-r*.44))*smoothstep(.05,.31,y);
    }
    float3 glow=0.;
    for(int layer=0;layer<3;layer++){
        float l=float(layer);
        float2 move=float2(cos(t+l),sin(t+l));
        float u=x + .017*sin(y*9.+x*6.+.61*move.x) + (.31*x-.074)*y +.022*l;

        float bend=.065*sin(5.3*u+.57*move.x+2.3*l)+.03*sin(u*9.6-.86*move.y+l);
        float wave=fb(float2(u*4.,2.+l*4.)+move*.26,6);
        float base=.26+.085*l+.24*u*u + bend+.139*wave + u*(l==1.?-.32:.25);
        if(layer==2)base-=.19;
        // The ribbon descends again across the outer ranges.
        float edge=smoothstep(.58,1.43,abs(u));
        float arc=.325+.115*sin(4.7*u+2.4*l+move.y*.52)+.05*cos(8.*u+l+move.x)+.12*wave+.07*l;
        base=mix(base,arc,edge);
        float h=y-base;
        float curtain=smoothstep(-.047,.022,h)*exp(-max(0.,h)*(8.+l*3.));
        float bands=fb(float2(u*15.+wave*3.,2.*l)+move*.57,6);
        float fine=noise(float2(u*330.+wave*41.+.5*move.y,2.1+move.x));
        float rays=noise(float2(u*620.+wave*76.+move.y,l+move.x));
        float intensity=(.39+.78*bands+.24*fine+.11*rays)*(.62+.38*sin(u*6.+l*3.4+move.x*.66));
        float3 hue=mix(float3(.036,1.03,.64),float3(.018,.61,.98),smoothstep(-.55,.55,u+wave));
        hue=mix(hue,mix(float3(.09,.57,1.),float3(.044,1.,.58),.5+.5*sin(x*5.+l)),edge*.9);
        hue=mix(hue,float3(.55,.14,1.01),smoothstep(.035,.225,h));
        glow+=hue*(curtain+.19*exp(-abs(h)*8.))*intensity*(layer==0?1.43:.76);
    }
    return c+glow;
}
float isle(float x){
    return max(0.,.035-sq((x-.324)*1.58)+.027*fb(float2(x*14.,.3),7));
}
float3 coast(float2 p,float t,float3 c) {
    float x=p.x,y=p.y;
    if(y>.18) return c;
    float dist=abs(x+.08);
    float h=(.089+.033*sin(x*7.1)*smoothstep(.95,1.5,dist))*min(dist*1.3,1.08)-.002+.07*fb(float2(6.*x,47.))+.004*noise(float2(426.*x,11.));
    if(y<h){
        float shade=.24+.76*(1.-smoothstep(.03,.83,dist));
        c=float3(.053,.105,.195)*shade+float3(.023,.081,.11)*exp(-y*50.);
    }
    float k=x*255.;
    for(int i=0;i<4;i++){
        float seed=floor(k)+33.*i;
        float2 id=float2(seed,38.);
        float a=rand2(id);
        float elevation=.004+.021*sq(rand2(id+3.))+.009*noise(float2(x*17.,4.));
        float d=length((float2(fract(k)-.5,p.y-elevation))*float2(3.8,940.));
        float intensity=(.26+1.12*noise(float2(x*15.,.2)))*smoothstep(.54,1.,a)*smoothstep(.12,.25,h*14.)*max(1.-smoothstep(.5,.83,abs(x+.2)),.88*exp(-sq((x+1.38)*5.))+.7*exp(-sq((x-1.62)*6.)));
        c+=float3(1.,.55,.23)*intensity*(1.36*exp(-d*d*2.)+.36*exp(-d*1.2));
        k+=.24;
    }
    float point=min(x*.38-.24,.091-.32*(x-.87));
    float land=max(isle(x),max(point, .33*(abs(x)-1.9))+.033*fb(float2(x*15.,.5)));
    float trees=land;
    for(int i=-2;i<=2;i++){
        float id=floor(x*130.)+float(i);
        float u=(id+rand2(float2(id,8.)))/130.;
        if(land<.004)continue;
        float height=(.017+.063*pow(rand2(float2(id,31.)),2.))*smoothstep(.024,.115,abs(u-.332));
        float branch=(.7+.53*noise(float2(id,y*410.)));
        trees=max(trees,land+height-abs(x-u)*4.5*branch);
    }
    if(y<trees) c=float3(.009,.023,.051)+.017*noise(p*520.);
    float2 q=p-float2(.333,.03);
    float gable=.026-abs(q.x+.012)*.96;
    float roof=max(gable,.014);
    if(abs(q.x)<.029 && q.y<roof && q.y>-.006) {
        c=float3(.115,.065,.059)*(.8+.2*sin(2100.*q.y));
        if(q.y>roof-.003)c=float3(.35,.45,.54);
        if(q.y>roof-.004&&q.y<roof-.003)c*=.24;
        if(abs(q.y-.006)<.004 && abs(sin((q.x-.001)*290.))<.68 && abs(q.x)<.023)c=float3(1.,.79,.35);
        if(abs(q.y-.016)<.002 && abs(q.x+.012)<.002)c=float3(1.,.64,.21);
    }
    c+=float3(.6,.25,.052)*exp(-length((q-float2(0.,.006))*float2(44.,89.)));
    return c;
}
float3 scene(float2 p,float t){
    float3 col=terrain(p,t);
    if(col.x<0.)col=sky(p,t);
    return coast(p,t,col);
}
kernel void render(device uchar4 *out [[buffer(0)]],constant float4 &params [[buffer(1)]],uint2 gid [[thread_position_in_grid]]) {
    if(any(gid>=uint2(params.xy))) return;
    float2 p=(float2(gid)+.5)/params.y;
    p=float2(p.x-.5*params.x/params.y,.637-p.y);
    float t=tau*params.z;
    float3 c;
    if(p.y<0.) {
        float depth=-p.y;
        float2 u=float2(p.x,1.5)/(depth+.105);
        float2 w=float2(cos(t),sin(t));
        float wave=fb(float2(u.x*2.8,u.y*19.)+w*1.3,5);
        wave+=.6*fb(float2(u.x*6.5,u.y*43.)-w*2.1,4);
        float2 q=float2(p.x+depth*wave*.083,depth*(1.+wave*.51));
        c=(scene(q,t)+scene(q+float2(.0005,.001+depth*.017*wave),t))*.5*float3(.65,.76,.85)*(.9-.73*depth);
        c+=float3(.005,.024,.043)*(.36+wave);
        c+=float3(.49,.21,.038)*exp(-sq((q.x-.333)/(depth*.13+.015))-depth*11.)*smoothstep(.015,.27,wave);
    } else c=scene(p,t);
    float2 vignette=p*float2(min(1.,1.778*params.y/params.x),1.);
    c*=1.-.19*dot(vignette,vignette);
    c+=.008*(rand2(float2(gid))-.5);
    out[gid.y*uint(params.x)+gid.x]=uchar4(float4(saturate(c),1.)*255.+.5);
}
