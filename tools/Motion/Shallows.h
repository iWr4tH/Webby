#pragma once
#include "Canvas.h"
namespace art {

Path roller(double h,double dx) {
	return Path({-2260,683+h*123})
		.c({-1270,369+h*382},{-1064,694+h*153},{-686,402+h*275})
		.c({-351,103+h*200},{-21+dx,105+h*87},{174+dx,338+h*53});
}

void ocean(Canvas& g) {
	g.sky({0xa55364,0xea8260,0xffdd90,0xfff1ba,0xdd7b5d});
	g.glow({399,494},635,0xffd17a);
	g.dot({399,499},89,0xfffce2);
	Random r{669};
	for (int i=0;i<240;i++) {
		double x=r(-2180,2110), y=r(0,400);
		g.glow({x,y},r(29,402),Color(0xffce91,r(.09,.41)),r(.012,.1));
	}
	for (int j=0;j<3;j++) {
		Path island({-2300,647});
		for (double x=-2300;x<2340;x+=5) {
			double y=600+28*j-92*exp(-sq((x-1080-220*j)/240.))+103*fbm(x*.004,2*j);
			island.line({x,y});
		}
		g.fill(island.line({2400,647}),mix(0xb77566,0x495068,j*.44));
	}
	g.shade(box(-2200,610,4400,400),{0,610},{0,995},{0xffb464,0x107381,0x042443});
	g.glow({399,631},386,Color(0xfde897,.9),.86);
	for (int j=0;j<4900;j++) {
		double x=r(-2200,2200), y=r(610,1000);
		g.line({x,y},{x+r(16,157),y+r(-9,8)},Color(r()<.54?0x0b4563:0xfcefa1,r(.05,.42)),r(.3,3.1));
	}
	for (int i=0;i<5;i++) {
		double x=700+i*325+r(-70,73), y=r(593,669),h=i==2?145:r(34,83);
		g.fill({{x-h*.44,y},{x+h*.5,y},{x+h*.25,y+10},{x-h*.28,y+10}},0x292942);
		g.fill(Path({x,y-h}).q({x+19,y-h*.39},{x+h*.4,y-8}).line({x,y-13}),0xfff9cf);
		g.fill({{x-3,y-h*.93},{x-3,y-11},{x-h*.36,y-8}},0x953941);
	}
	// The curling lip and the hollow beneath it follow separate splines.
	Path wall=roller(0,0);
	wall.c({-123,206},{-304,581},{51,719})
		.c({695,953},{1191,502},{2283,737}).line({2290,1010}).line({-2260,1010});
	g.shade(wall,{-291,191},{-492,935},{0x72e4c4,0x057e86,0x00506c,0x0a2749,0x0a405a});
	g.clip(wall);
	g.glow({-115,246},466,Color(0xc1ffd1,.75));
	for (int j=0;j<1750;j++) {
		double h=r(), dx=r(-136,309);
		auto path=roller(h,dx);
		path.c({60+dx,-50+510*h},{-633+336*h,632},{405+dx,829+151*h});
		g.stroke(path,Color(j%3?0xb4ffe1:0x062749,r(.012,.12)),r(.3,3.1));
	}
	for (int i=0;i<12000;i++) {
		double x=r(-2170,2220),y=r(691,1008);
		double lace=fbm(x*.012,y*.042,4);
		if (lace>.12) g.dot({x,y},r(2,28),Color(0xbfeadb,r(.11,.68)),.19);
	}
	g.restore();
	g.stroke(roller(0,0),0xfff9dd,9);
	// Spray along the crest, including the arc of falling white water.
	for (int i=0;i<4500;i++) {
		double u=r(), x=-686+860*u;
		double y=402*pow(1-u,3)+3*u*(1-u)*(103+2*u)+338*pow(u,3);
		g.dot({x+r(-34,32),y+r(-58,22)*r()},r(.6,12),Color(i%2?0xfffada:0xe4fceb,r(.3,.98)),.81);
	}
	g.patina(1.17);
}
void spindrift(Canvas& g,double t) {
	Random r{292};
	for (int j=0;j<860;j++) {
		double u=fract(r()+t*(j%3+3)/tau);
		Point p{r(80,176)+159*u,289-95*u+472*u*u+r(-48,35)};
		g.dot(p,r(.7,6.5),Color(0xfffce3,sin(pi*u)));
	}
	for (int j=0;j<235;j++) {
		double u=fract(r()+t*2/tau);
		double x=r(-2200,2150),y=r(758,949)+32*sin(x*.005+2*t);
		g.stroke(Path({x+115*u,y}).q({x+51+115*u,y-12},{x+99+115*u,y+2}),
			Color(j%3?0x62d8cf:0xf6ffe4,.79*sin(pi*u)),r(.9,3.1));
	}
	for (int j=0;j<70;j++) {
		double u=sin(j+t*5);
		g.rect(r(309,526),r(614,764),r(13,70),r(1,4),Color(0xfffacc,u*u));
	}
}

void pond(Canvas& g) {
	Random r{867};
	g.sky({0x113338,0x246b63,0x0a4048,0x082333});
	g.filter([](double x,double y, Color c) {
		double n=fbm(x*.003,y*.004,6);
		double caustic=fbm(x*.012+n*2,y*.014-n*2,4);
		return mix(c.light(1+n*.8),0x8bc288,.29*exp(-sq(caustic*16)));
	});
	for (int i=0;i<560;i++) {
		double x=r(-2250,2250), y=r(-61,1077);
		if (abs(y-500)<302 && cos(x*.005)>.23) continue;
		if (abs(y-500)<255) continue;
		double s=r(12,96);
		g.dot({x+9,y+14},s,Color(0x001818,.47),.82);
		g.local({x,y},r(0,tau),s,s*.88);
		Path pad=arc({},1,.22,6.08).line({0,0}).close();
		Color green=mix(0x156f5b,0xb2bd51,r());
		g.shade(pad,{-1,0},{1,0},{green,green.light(.58)});
		g.stroke(pad,green.light(1.31),.016);
		for (int j=1;j<20;j++) g.line({},polar(.96,tau*j/20),Color(0xefffb1,.38),.009);
		if (i%11==0) {
			for (int k=0;k<16;k++) {
				g.local({},k*2.4);
				g.shade(oval({0,.31},.122,.42),{0,0},{0,.7},{0xfb8769,0xfff6db});
				g.restore();
			}
			g.dot({},.155,0xffca38);
		}
		g.restore();
	}
	g.patina();
}

// Each fish turns about the spine. Tail lobes flex against the wake.
void carp(Canvas& g,Point p,double angle,double scale,double phase,uint32_t seed) {
	g.local(p,angle,scale,scale);
	Random r{seed};
	g.dot({-21,29},238,Color(0x011520,.34),.36);
	double swing=sin(phase);
	g.local({-162,0},swing*.39);
	for (int s:{-1,1}) {
		g.local({},0,1,s);
		Path tail=Path({21,-14}).c({-73,-32},{-100,13},{-133,67}).q({-46,33},{7,16});
		g.shade(tail,{-123,54},{-7,0},{Color(0xfceaa9,.57),0xfffbda,0xf1772a});
		for (int j=0;j<8;j++) g.line({0,7},{-106+j*7,48-6*j},0xffbf70,1.3);
		g.restore();
	}
	g.restore();
	for (int s:{-1,1}) {
		g.local({80,s*38},s*.19*swing,1,s);
		g.fill(Path({0,0}).q({-32,103},{-105,75}).line({-61,0}),Color(0xffefc3,.82));
		for (int j=0;j<8;j++) g.line({-12,6},{-96+j*8,71},0xc89658,1);
		g.restore();
	}
	Path fish=Path({-192,-12}).c({-84,-18},{62,-147},{172,-20})
		.q({188,0},{172,20}).c({67,138},{-63,16},{-192,12});
	g.shade(fish,{0,-72},{0,67},{0xd4be98,0xfffef4,0xe2be95});
	g.clip(fish);
	for (int j=0;j<12;j++) {
		Point spot{r(-172,110),r(-57,57)};
		Color tint=j%3?0xf24014:0x16222d;
		for (int k=0;k<13;k++) g.dot(spot+Point{r(-25,25),r(-20,20)},r(13,29),tint);
	}
	g.dot({143,0},24,0xff431c);
	for (int j=-11;j<8;j++) for (int i=-5;i<=5;i++)
		g.stroke(arc({j*15,i*16+(j%2)*8},11,2.19,4.07),Color(0xd69649,.44),1.6);
	g.glow({42,0},116,Color(0xfffcdf,.4),.16);
	g.restore();
	for (int s:{-1,1}) {
		g.dot({132,s*41},9,0xffb030);
		g.dot({133,s*41},6,0x080b1c);
		g.dot({135,s*40},2,0xfffbef);
		g.stroke(Path({169,s*12}).q({213,s*31},{189,s*46}),0xffe2be,2);
	}
	g.restore();
}

void brocade(Canvas& g,double t) {
	for (int i=-4;i<=4;i++) {
		double a=2.1*i;
		Point p{i*545+58*cos(t+a),500+128*sin(i*5.6)+57*sin(t*2+a)};
		double angle=i*.93-.54+.17*sin(2*t+a);
		carp(g,p,angle,i==0?1.19:.73+.18*sin(a),t*5+a,217+i*83);
		for (int j=0;j<3;j++) {
			double u=fract(t*2/tau+j/3.+a);
			Point wake=p-polar(197,angle);
			g.stroke(oval(wake,27+u*152,21+u*109),Color(0xe6f6c0,.43*sin(pi*u)),2.3);
		}
	}
}
} // namespace art
