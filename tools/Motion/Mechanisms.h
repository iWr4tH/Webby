#pragma once
#include "Canvas.h"
namespace art {

// Brass ferrules, milled teeth, inset spokes, and polished jewel bearings.
void bezel(Canvas& g,Point p,double radius) {
	double r=radius;
	g.shade(oval(p,r,r),p-Point{r*.8,r*.7},p+Point{r*.7,r},
		{0x573318,0xffda86,0x906337,0x3a1c13,0xffdc91});
	g.stroke(oval(p,r*.91,r*.91),0x64351e,r*.04);
	g.dot(p,r*.84,0x091817);
	g.stroke(oval(p,r*.84,r*.84),0xf8c774,r*.018);
}
void gear(Canvas& g,Point p,double radius,int teeth,double angle,Color c) {
	double step=tau/teeth;
	g.local(p,angle,radius/100,radius/100);
	Path outline({95,0});
	for (int i=0;i<teeth;i++) {
		double a=i*step;
		outline.line(polar(96,a)).line(polar(105,a+.09*step))
			.line(polar(105,a+.49*step)).line(polar(96,a+.58*step));
	}
	outline.close();
	// Opposite winding cuts the inner circle out of the metal.
	outline.move({81,0});
	CGPathAddArc(outline.p,nullptr,0,0,81,0,-tau,true);
	g.stroke(outline,0x180b09,6);
	g.shade(outline,polar(-99,-angle+.9),polar(99,-angle+.9),
		{c.light(.37),c.light(1.5),c,c.light(.49),c.light(1.34)});
	g.stroke(outline,c.light(1.35),1.2);
	g.stroke(oval({},89,89),c.light(.49),2);
	for (int i=0;i<8;i++) {
		g.local({},i*pi/4);
		g.shade({{9,-13},{84,-6},{84,6},{9,13}},{30,-9},{30,12},{c.light(1.4),c,c.light(.49)});
		g.dot({76,0},3,0x26150c);
		g.dot({75,-1},1.6,0xffeca8);
		g.restore();
	}
	bezel(g,{},33);
	g.dot({},18,0x8b302a);
	g.glow({-6,-7},18,0xffb14d);
	g.dot({-5,-7},4,0xfffdea);
	g.restore();
}

void orrery(Canvas& g) {
	Random r{889};
	g.sky({0x0b1316,0x37504b,0x191e1a,0x090d10});
	for (int i=0;i<53;i++) {
		Point p{r(-2190,2190),r(-230,1200)};
		gear(g,p,r(52,297),32,r(0,tau),0x785437);
	}
	g.rect(-2200,0,4400,1000,Color(0x001419,.64));
	for (int j=0;j<19;j++) {
		double y=r(10,981), x=r(-2300,1970), h=r(18,52);
		g.shade(box(x,y,771,h),{x,y},{x,y+h},{0x412117,0xd68243,0x703e23,0x281412});
		for (int k=0;k<6;k++)
			g.shade(box(x+150*k,y-3,19,h+6,3),{0,y-3},{0,y+h+3},{0x482515,0xf3c676,0x85562a,0x180f0d});
	}
	for (int s:{-1,1}) {
		for (int j=0;j<3;j++) {
			Point p{s*(565+480*j),j%2?766:226};
			bezel(g,p,136);
			for (int k=0;k<37;k++) {
				double a=pi*(.82+k/26.);
				g.line(p+polar(87,a),p+polar(104,a),0xbca173,2);
			}
			g.line(p,p+polar(83,-j-1),0xdb6542,4);
			g.dot(p,12,0x8c6d47);
		}
	}
	g.local({0,55},0,.89,.89);
	Point center{0,500};
	bezel(g,center,422);
	for (int j=0;j<180;j++) {
		double a=j*tau/180;
		g.line(center+polar(j%5?322:302,a),center+polar(343,a),0xeab164,j%5?1.7:4);
		if (j%15==0) {
			Point p=center+polar(384,a);
			g.dot(p,12,0x311510);
			g.dot(p,8,0xffbb66);
			g.glow(p,36,Color(0xff9b35,.58));
		}
	}
	g.stroke(oval(center,288,288),0xb16c32,4);
	g.glow(center,312,Color(0x1abbc8,.34));
	for (int i=0;i<230;i++) g.dot(center+polar(r(18,271),r(0,tau)),r(.7,2.6),0xfbc880);
	g.restore();
	g.patina(1.42);
}
void escapement(Canvas& g,double t) {
	for (int s:{-1,1}) {
		g.local({0,0},0,s,1);
		// 48:24:48 train, one revolution of the driver per film.
		for (int j=0;j<5;j++) {
			double x=651+j*383;
			gear(g,{x,495},j%2?128:256,j%2?24:48,j%2?-2*t-.021:t,j%2?0x87b5a9:0xbd793d);
		}
		g.restore();
	}
	g.local({0,500},0,.89,.89);
	gear(g,{-97,-51},141,36,t,0xd79956);
	gear(g,{104,-8},69,18,-2*t+.11,0x75c3ba);
	gear(g,{19,134},82,24,t*2,0xb66c41);
	for (int j=0;j<2;j++) {
		g.local({},j?t-.8:2*t+2);
		double h=j?204:288;
		g.fill({{0,-h},{13,-h+42},{6,-h+55},{10,68},{0,99},{-10,68},{-6,-h+55},{-13,-h+42}},j?0xffda96:0x64e5df);
		g.line({0,37},{0,-h+18},0x63371c,2);
		g.restore();
	}
	bezel(g,{},41);
	g.glow({},37,0xff6735);
	g.dot({},10,0xfffdd0);
	g.restore();
}

// Span the void between staggered ranks of basalt piers. Every successive
// arch is smaller and bluer. Warm pinpricks give the vault its scale.
void gallery(Canvas& g) {
	Random r{173};
	g.sky({0x060e16,0x1d3e4e,0x83ccd0,0x195365,0x050813});
	g.glow({0,519},560,0xffd997);
	for (int level=0;level<5;level++) {
		double pitch=267*pow(1.57,level), spring=411-level*23, width=pitch*.22;
		Color stone=mix(0x336476,0x0a0b16,level*.25);
		for (int i=-10;i<=10;i++) {
			double x=(i+.5)*pitch;
			if (fabs(x)>2280+pitch) continue;
			double side=x>0?-1:1;
			g.local({x,0},0,side,1);
			for (int k:{-1,1}) {
				Path rib=Path({k*width*.22,546}).q({0,spring-13},{k*pitch*.5,spring-pitch*.35});
				g.stroke(rib,stone,width*.82);
				g.stroke(rib,stone.light(1.42),width*.43);
				g.stroke(rib,stone,width*.28);
			}
			g.rect(-width*.5,0,width,1000,stone);
			for (int j=0;j<39;j++) {
				double dx=r(-.5,.47)*width;
				g.rect(dx,0,width*r(.01,.06),1000,stone.light(r(.47,1.33)));
			}
			g.rect(width*.44,0,width*.065,1000,stone.light(2.7));
			for (int j=0;j<9;j++) {
				double y=j*126+31;
				g.rect(-width*.58,y,width*1.16,14,stone.light(.64));
				g.rect(-width*.58,y,width*1.16,2,stone.light(2.42));
				for (int k=0;k<8;k++) {
					double xx=r(-.5,.5)*width;
					g.rect(xx,y+4,3,6,0xffc471);
				}
				g.glow({width*.44,y},52,Color(0xff7b29,.48));
			}
			g.restore();
		}
		if (level<4) g.rect(-2200,0,4400,1000,Color(0x67939b,.124));
	}
	for (int i=-3;i<=3;i++) {
		double x=i*676;
		g.fill({{x,0},{x+96,0},{x-252,887},{x-510,882}},Color(0xb0e6ee,.087));
		g.glow({x,0},387,Color(0x82d9eb,.17));
	}
	for (double y:{559.,762.}) {
		g.rect(-2200,y,4400,13,0x141521);
		for (int j=-60;j<60;j++) {
			double x=j*41;
			g.stroke({{x,y},{x+20,y+31},{x+41,y}},0x151623,4);
			g.line({x,y},{x,y-10},0x1c222d,1.7);
			g.dot({x,y-8},2.3,0xffd998);
			if (j%4==0) g.glow({x,y-9},38,Color(0xff7b32,.81));
		}
		g.line({-2200,y+31},{2200,y+31},0x1c2029,4);
	}
	for (int s:{-1,1}) {
		g.local({},0,s,1);
		for (int i=0;i<3;i++) {
			double x=256+i*766, y=720-i*88;
			g.stroke({{x+150,y},{x,y-311},{x+188,y-242},{x+222,y}},0x090d14,16);
			for (int j=0;j<12;j++) g.line({x+14*j,y-311+5*j},{x+206,y-242},0x171522,3);

			g.rect(x+123,y-7,142,20,0x0b111b);
			g.rect(x+141,y+12,103,1000-y,0x10101b);
			for (int j=0;j<6;j++) {
				g.rect(x+149+j*15,y+21,4,1000-y,0x25202a);
				g.dot({x+151+j*15,y+1},2.5,0xf6a345);
			}
			g.dot({x,y-311},24,0x11131b);
			g.stroke(oval({x,y-311},19,19),0xb25828,4);
		}
		for (int i=0;i<6;i++) {
			Path wall({0,1060});
			for (double x=0;x<2220;x+=6) {
				double y=942+25*i-.143*x-86*sin(x*.008)+136*fbm(x*.008,i,6);
				wall.line({x,y});
				if (i<4 && r()<.13) g.glow({x,y-12},28,0xef6821);
			}
			g.fill(wall.line({2230,1100}),mix(0x232335,0x02040a,i*.2));
		}
		g.restore();
	}
	g.patina(1.5);
}
void hoists(Canvas& g,double t) {
	for (int s:{-1,1}) for (int i=0;i<3;i++) {
		double x=s*(256+i*766), y=615-i*87+132*sin(t*2+s+i*3);
		for (int d:{-1,1}) g.line({x+d*8,409-i*88},{x+d*8,y},0x100f16,3);
		g.local({x,y},.085*cos(t*2+s+i*3));
		g.stroke({{-36,41},{0,0},{36,41}},0x090f16,6);
		g.fill({{-44,39},{44,39},{33,95},{-33,95}},0x10111b);
		g.rect(-42,47,84,7,0xa0401c);
		for (int j=-2;j<=2;j++) g.rect(j*13-3,61,6,17,0xffae38);
		g.glow({0,70},117,Color(0xff691f,.54));
		g.restore();
	}
	Random r{393};
	for (int j=0;j<250;j++) {
		double u=fract(t*2/tau+r());
		Point p{r(-2110,2110)+22*sin(3*t+j),r(880,1166)-612*u};
		g.dot(p,r(1,3),Color(0xffb75d,sin(pi*u)));
		if (j%7==0) g.glow(p,19,Color(0xff7d28,.64*sin(pi*u)));
	}
}
} // namespace art
