#pragma once
#include "Canvas.h"
namespace art {

void trench(Canvas& g) {
	g.sky({0x065575,0x063857,0x07153d,0x050719,0x02051a});
	Random r{538};
	for (int i=0;i<82;i++) {
		double x=r(-2200,2400);
		g.shade({{x,0},{x+r(4,133),0},{x-71,786},{x-414,786}},{0,0},{0,786},
			{Color(0x4eedf7,r(.005,.066)),Color(0x4eedf7,0)});
	}
	for (int i=0;i<5500;i++) {
		double radius=pow(r(),6)*4+.54;
		Point p{r(-2200,2200),r(0,999)};
		g.dot(p,radius,Color(0x7ce3ff,r(.06,.47)));
		if (i%7==0) g.glow(p,radius*5,Color(0x2de2ff,.24));
	}
	for (int j=0;j<4;j++) {
		Path abyss({-2210,1010});
		for (double x=-2200;x<2240;x+=7) {
			double y=761+j*76+120*sin(x*.006)+238*fbm(x*.003,j*123,6);
			abyss.line({x,y});
		}
		g.fill(abyss.line({2240,1020}),mix(0x082548,0x010619,j/3.));
	}
	g.patina(.75);
}

void jelly(Canvas& g,Point p,double scale,double a,Color c) {
	double breath=sin(a);
	g.local(p,.18*sin(a*.5),scale,scale);
	g.glow({0,-28},411,c.alpha(.24));
	for (int j=-13;j<=13;j++) {
		Path strand;
		for (int k=0;k<=79;k++) {
			double u=k/79.,x=j*(11-5*u)+61*u*sin(u*6-a*.5)+17*cos(13*u-a+j);
			Point q{x,u*(403+69*cos(4*j))};
			if (!k) strand.move(q); else strand.line(q);
			if (k%7==2 && j%3==0) g.dot(q,2.8,0xffcaef);
		}
		g.stroke(strand,c.alpha(.16+.44*sq(sin(j*4))),j%4?1.64:3.7);
	}
	for (int j=-3;j<=3;j++) {
		for (int k=0;k<52;k++) {
			double u=k/52.,x=j*25+22*sin(u*11+j*5-a);
			g.stroke(oval({x,u*(273+j*24)},(1.2-u)*(7+11*sq(cos(a+u*13+j))),10),c.alpha(.48),2.7);
		}
	}
	g.local({},0,1+.085*breath,1-.087*breath);
	Path cap=Path({-195,8}).c({-206,-248},{191,-245},{195,8}).c({130,50},{-147,46},{-195,8});
	g.shade(cap,{0,-176},{0,35},{0xf1fffe,c,c.light(.54).alpha(.74),c.alpha(.22)});
	g.stroke(cap,c,3);
	for (int k=-7;k<=7;k++) {
		double x=26*k;
		g.stroke(Path({0,-180}).c({x*.6,-175},{x*1.18,-96},{x,8}),Color(0xfcf7ff,.55),2.4);
		g.stroke(Path({x-13,8}).q({x,38+7*sin(a+k)},{x+13,8}),0xffd7f9,3.6);
		g.dot({x,6},5.2,0xffefed);
	}
	g.glow({0,-81},135,Color(0xffc6fb,.79+.19*breath));
	g.glow({0,9},202,c.alpha(.74),.24);
	g.restore(); g.restore();
}
void medusae(Canvas& g,double t) {
	Random r{48};
	for (int i=0;i<19;i++) {
		double x=i*234-2090;
		double scale=r(.17,.41), y=r(287,694);
		if (i==9) { x=-13; scale=1.01; y=379; }
		if (i==3) { scale=.8; y=473; }
		if (i==15) { scale=.84; y=463; }
		if (i==10 || i==2 || i==14) continue;
		double a=4*t+i*5.42;
		jelly(g,{x+40*sin(t+i),y+27*cos(2*t+i)+9*sin(a)},scale,a,i%3==0?0xff569e:0x13dbf1);
	}
}

void poppy(Canvas& g,Point p,double size,double skew,Color color,uint32_t seed) {
	Random r{seed};
	g.local(p,skew,size,size*.84);
	for (int j=0;j<7;j++) {
		g.local({},j*tau/7+r(-.2,.2),r(.8,1.17),r(.75,1.13));
		Path petal=Path({0,0}).c({-82,-23},{-174,-172},{-83,-194});
		for (int k=0;k<=42;k++) petal.line({k*4-83,-196-36*sin(k*pi/42)+r(-4,4)});
		petal.c({152,-141},{89,-43},{0,0});
		g.shade(petal,{0,0},{-39,-208},{0x2d1023,color.light(.58),color,mix(color,0xffdf92,.39)});
		g.clip(petal);
		for (int k=0;k<109;k++) {
			double x=r(-128,127);
			g.stroke(Path({0,0}).q({x*.68,-104},{x,-238}),Color(k%3?0xffd880:0x601829,r(.045,.27)),r(.4,2));
		}
		g.restore(); g.restore();
	}
	for (int i=0;i<134;i++) {
		double a=r(0,tau);
		Point tip=polar(r(33,68),a);
		g.line({0,0},tip,0x3d1723,2);
		g.dot(tip,r(2.1,5.5),i%5?0x281626:0xf2b54e);
	}
	g.dot({},33,0x18242a);
	for (int j=0;j<19;j++) g.line({},polar(28,j*tau/19),0xa29049,4);
	g.restore();
}

void garden(Canvas& g) {
	g.sky({0x0a1516,0x364032,0x6a6239,0x212315,0x060e0e});
	Random r{777};
	g.glow({420,195},940,Color(0xffba4c,.59));
	for (int j=0;j<460;j++) g.glow({r(-2190,2190),r(0,859)},r(7,147),Color(0xfade71,r(.018,.38)));
	for (int j=0;j<400;j++) {
		double x=r(-2210,2210),y=r(383,980);
		Path stem=Path({x,1030}).q({x+77,y+136},{x+12,y});
		g.stroke(stem,Color(0x122e22,r(.36,1)),r(1.3,6));
		g.dot({x+12,y},r(4,16),0x63623a,1.8);
		g.dot({x+8,y-10},3,0xefbc57);
	}
	for (int j=0;j<34;j++) {
		double x=r(-2260,2200),y=r(498,1023);
		poppy(g,{x,y},r(.12,.41),r(-.7,.7),0xb53419,j*211);
	}
	for (int i=-4;i<=4;i++) {
		double x=i*518,y=485+103*sin(i*1.71);
		g.stroke(Path({x-99,1022}).q({x+108,724},{x,y}),0x18241a,19);
		for (int s:{-1,1}) {
			g.local({x-4,819+71*sin(i*4.+s)},s*(1.03+.33*cos(i*7.+s)));
			g.shade(Path({0,0}).q({108,-134},{0,-308}).q({-94,-112},{0,0}),{-44,-140},{48,-140},
				{0x485731,0x13251b,0x5b642c});
			g.restore();
		}
		poppy(g,{x,y},i==0?1.24:r(.53,.97),r(-.66,.59),i%3?0xff4018:0xff781e,i*17+93);
	}
	g.patina(1.32);
}
void pollinators(Canvas& g,double t) {
	Random r{642};
	for (int j=0;j<307;j++) {
		double u=fract(r()+t/tau);
		Point p{r(-2190,2190)+57*cos(t*2+j),r(515,1230)-715*u};
		g.dot(p,r(1.4,4),Color(0xffea83,sin(pi*u)));
	}
	for (int j=-3;j<=3;j++) {
		double a=t*2+j;
		g.local({j*616+203*cos(a),388+135*sin(a)+38*sin(t*5+j)},.28+.41*cos(a));
		for (int s:{-1,1}) {
			g.local({},0,s*(.58+.4*cos(t*31+j)),1);
			Path wing=Path({0,4}).c({43,-84},{102,-68},{63,-19}).q({79,32},{6,16});
			g.shade(wing,{0,0},{72,-21},{0x805234,0xffeda2,0x371d27});
			g.dot({46,-17},11,0x391425);
			g.dot({46,-17},6,0xffb85a);
			g.line({0,-14},{14,-35},0x261424,2);
			g.restore();
		}
		g.dot({},6,0x261424,4.5);
		g.restore();
	}
}
} // namespace art
