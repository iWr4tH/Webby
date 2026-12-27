#pragma once
#include "Canvas.h"
namespace art {

void basalt(Canvas& g,Point p,double w,double h,Color rock,uint32_t seed) {
	Random r{seed};
	g.local(p,0,w,h);
	std::vector<Point> edge;
	for (int i=0;i<11;i++) {
		double a=(i+.32)*tau/11, u=r(.89,1.11);
		double x=cos(a), y=sin(a);
		edge.push_back({copysign(pow(abs(x),.65),x)*u,copysign(pow(abs(y),.65),y)*u});
	}
	Path stone;
	for (int i=0;i<11;i++) {
		if (!i) stone.move(edge[i]); else stone.line(edge[i]);
	}
	stone.close();
	g.fill(stone,rock);
	Point center{-.24,-.29};
	for (int j=0;j<11;j++) {
		Point a=edge[j],b=edge[(j+1)%11];
		double sun=.55-.42*(a.x+a.y);
		Color face=mix(0x181531,rock,sun+r(-.32,.32));
		g.fill({a,b,center},face);
		Point c=a*.72+center*.28, d=b*.72+center*.28;
		Color chamfer=mix(0x29223b,0xf6b984,sun*.87);
		g.fill({a,b,d,c},chamfer);
		g.line(a,b,mix(chamfer,0xffccd1,.44),.012);
	}
	for (int i=0;i<61;i++) {
		Point a{r(-.75,.74),r(-.59,.64)};
		g.dot(a,r(.004,.034),Color(i%3?0x110f26:0xf6bc88,.38),.69);
	}
	g.restore();
}
void geode(Canvas& g,Point p,double angle,double s,Color c) {
	g.local(p,angle,s,s);
	g.shade({{-27,0},{-30,-91},{2,-147},{29,-100},{28,1}},{0,-139},{0,-12},{0xffe8ed,c,0x283255});
	g.fill({{-30,-91},{3,-82},{2,-147}},Color(0xf4ffff,.7));
	g.fill({{3,-82},{29,-100},{28,1},{-2,1}},Color(0x22174a,.47));
	g.line({-27,-91},{2,-147},0xfff5cb,3);
	g.restore();
}
void badlands(Canvas& g) {
	g.sky({0x1e1951,0x733788,0xe06b7c,0xffcb6e,0x611942});
	g.glow({-431,446},707,Color(0xffb353,.65));
	Random r{73};
	for (int j=0;j<1354;j++) g.dot({r(-2150,2150),r(0,412)},r(.4,2.1),Color(0xffe8c7,r(.2,.95)));
	for (int s:{-1,1}) {
		Point p{s*1216,447+s*19};
		double radius=s==1?212:137;
		g.shade(oval(p,radius,radius),p-Point{radius,radius},p+Point{radius*.4,radius},
			{0xffcd95,0xed767e,0x933e7d,0x3a285d});
		g.glow(p,radius*1.82,Color(0xff907e,.27));
	}
	for (int j=0;j<4;j++) {
		Path cliff({-2200,1100});
		for (double x=-2200;x<=2200;x+=7) {
			double n=fbm(x*.0026,j*788,5);
			cliff.line({x,591+j*78+230*n-201*smooth((n+.52)*-16)});
		}
		g.shade(cliff.line({2200,1100}),{0,472+j*83},{0,880+j*53},{mix(0xc14666,0x1b1540,j*.32),0x552353});
	}
	for (int j=0;j<410;j++) {
		double x=r(-2310,2310),y=r(801,1076);
		if (abs(x)<400) continue;
		if (j%6==0) geode(g,{x,y},r(-.6,.6),r(.42,2.9),j%5?0x3af8de:0xff7b7f);
		basalt(g,{x,y},r(29,146),r(14,56),0x843e6b,j*78);
	}
	g.glow({0,843},440,0x18c6ce,.28);
	g.dot({0,856},216,0x2c103a,.14);
	g.patina(1.4);
}
void greeting(Canvas& g,double t) {
	Random r{467};
	for (int i=0;i<41;i++) {
		double x=r(-2190,2190);
		if (abs(x)<511) continue;
		double a=t*(i%3+1)+i;
		Point p{x,r(330,741)+37*cos(a)};
		double s=r(.14,.82);
		g.glow(p,143*s,Color(0x4cffff,.49+.31*cos(a)));
		geode(g,p,.47*sin(a),s,0x2afcfb);
	}
	g.local({0,19*cos(t*3)});
	for (int s:{-1,1}) {
		basalt(g,{s*96,761+8*sin(4*t+s)},81,49,0x676080,381+s);
		basalt(g,{s*184,593},56,48,0x8b6f84,714+s);
		g.local({s*239,617},s==1?-2.14+.3*sin(t*7):.27+.17*cos(t*3));
		basalt(g,{0,15},43,50,0x746584,486+s);
		basalt(g,{0,109},78,54,0x8d7785,438+s);
		for (int j=-1;j<=1;j++) basalt(g,{j*41,167-abs(j)*10},18,33,0xa47784,88+j);
		g.restore();
	}
	basalt(g,{0,621},153,115,0x916b77,128);
	geode(g,{0,690},0,.71,0x19eee3);
	g.glow({0,624},109,Color(0x49fff2,.49+.24*cos(6*t)));
	g.local({0,381},sin(t*2)*.053);
	for (int s:{-1,1}) {
		basalt(g,{s*282,-41},42,71,0x957588,164+s);
		geode(g,{s*194,-91},s*.45,.86,0x1ddddd);
	}
	basalt(g,{},274,176,0x806f85,93);
	// Three crystals sprout from a fissure in the crown.
	for (int j=-1;j<=1;j++) geode(g,{j*39,-141},j*.42,.77-abs(j)*.27,0x28ffed);
	for (int s:{-1,1}) {
		double blink=1-.95*pow(.5+.5*cos(4*t+1.4),63);
		Point p{s*105,-6};
		g.dot(p,57,0x271529,1.16);
		g.dot(p,50,0x090925,1.14);
		g.glow(p,107,Color(0x08e3f8,.51*blink));
		g.local(p,0,1,blink);
		g.dot({5*sin(t*2),-4},29,0x8efff6,1.35);
		g.dot({-7,-17},13,0xffffff);
		g.restore();
		g.dot({s*155,48},25,Color(0xff897a,.61),.37);
	}
	g.stroke(Path({-41,49}).q({-2,91},{43,45}),0x131229,13);
	g.stroke(Path({-32,53}).q({0,82},{35,49}),0x55ffee,3);
	g.restore(); g.restore();
}

void dunes(Canvas& g) {
	Random r{6594};
	g.sky({0x56284c,0xe5653d,0xffbb50,0xffd692,0xef7b33});
	g.dot({-156,399},229,0xffe7ad);
	g.glow({-156,399},524,Color(0xffda72,.55));
	for (int i=0;i<14;i++) {
		double x=r(-2172,2172),y=r(420,551);
		Color c=0xbd5743;
		for (int k=0;k<43;k++) {
			double xx=x+r(-180,180),h=r(27,150);
			g.rect(xx,y-h,53,h+250,c);
			g.rect(xx+4,y-h+4,5,h+40,Color(0xef9b53,.64));
			for (int n=0;n<3;n++) g.fill(box(xx+15+n*11,y-h+15,6,16,3),0x93393b);
			if (k%3==0) g.dot({xx+26,y-h},25,c);
			if (k%7==0) {
				g.rect(xx,y-h-79,16,119,c);
				g.rect(xx-5,y-h-68,26,9,c);
				g.fill({{xx-1,y-h-79},{xx+8,y-h-143},{xx+17,y-h-79}},c);
			}
		}
	}
	for (int j=0;j<9;j++) {
		Path dune({-2200,1000});
		for (double x=-2200;x<=2200;x+=8) {
			double y=491+j*65+79*sin(x*.0031+j*5.)+57*cos(x*.005+j*1.47);
			dune.line({x,y});
		}
		dune.line({2200,1100});
		Color c=mix(0xffbc53,0x7d2842,j*.113);
		g.shade(dune,{0,425+j*65},{0,621+65*j},{0xffbb54,c,c.light(.59)});
		g.stroke(dune,Color(0xffd265,.54),2);
	}
	// Monumental pierced sandstone gate, worn stepped voussoirs.
	for (int s:{-1,1}) {
		g.local({},0,s,1);
		for (int i=0;i<2;i++) {
			double x=i?1611:587, y=i?153:4;
			Path half=Path({x+212,1060}).line({x+212,0}).line({i?953:0,0}).line({i?953:0,141+y})
				.c({x-221,182+y},{x-101,408+y},{x-132,496+y})
				.line({x-132,1050});
			g.shade(half,{x-132,0},{x+212,0},{0x963532,0x471631,0x240f27});
			g.stroke(half,0x41142a,18);
			for (int k=0;k<13;k++) {
				double dx=x+23*k-118;
				g.rect(dx,461+y,6,610,0x542038);
			}
			for (int j=0;j<8;j++) {
				g.rect(x-168,391+y+13*j,413,11,j%3?0x591b32:0xff9754);
			}
			for (int j=0;j<13;j++) {
				Point p{x-71,515+y+j*39};
				g.stroke({p,p+Point{18,19},p+Point{0,38},p+Point{-18,19},p},0xd5713a,2);
			}
			g.line({x-167,678},{x-167,i?314:241},0x251428,8);
			g.dot({x-167,i?307:234},13,0xffc45b);
		}
		g.restore();
	}
	g.patina(1.37);
}
void pennants(Canvas& g,double t) {
	for (int s:{-1,1}) for (int i=0;i<2;i++) {
		g.local({s*(i?1444:420),i?329:253},0,-s,1);
		for (int j=0;j<45;j++) {
			double u=j/45.,x=u*227;
			auto hem=[=](double v) { return sin(v*tau+t*4+i)*31*v+v*17; };
			double y=hem(u), v=(j+1)/45., next=hem(v);
			g.fill({{x,y},{x+5.3,next},{x+5.3,next+143-117*v},{x,y+143-117*u}},
				mix(0x9b1325,0xff6332,.5+.46*sin(u*tau+t*4+i)));
			g.line({x,y+11},{x+5.3,next+11},0xfac65c,3);
		}
		g.restore();
	}
	for (int j=0;j<28;j++) {
		double x=239*cos(j*41)+88*sin(t+j*.11), y=319+j*6+22*sin(t*2+j);
		double wing=9*sin(11*t+j);
		g.stroke(Path({x-16,y+wing}).q({x-5,y-2},{x,y}).q({x+6,y-2},{x+15,y+wing}),0x611c2b,2.5);
	}
	Random r{38};
	for (int j=0;j<210;j++) {
		double u=fract(r()+t*2/tau), x=r(-2280,2100)+332*u, y=r(596,958)+29*sin(t*2+j);
		g.line({x,y},{x+23,y-2},Color(0xffce7a,.41*sin(pi*u)),2);
	}
}
} // namespace art
