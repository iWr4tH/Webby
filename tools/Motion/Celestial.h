#pragma once
#include "Canvas.h"
namespace art {

void stars(Canvas& g, uint32_t seed, int count) {
	Random r{seed};
	for (int i=0;i<count;i++) {
		Point p{r(-2150,2150),r(0,1000)};
		Color c=mix(0x7ed4ff,0xfff3be,r());
		double size=.3+pow(r(),7)*2.1;
		g.dot(p,size,c.alpha(r(.25,1)));
		if (i%18==0) g.glow(p,size*12,c.alpha(.49));
		if (i%111==0) {
			g.line(p-Point{9,0},p+Point{9,0},c,1);
			g.line(p-Point{0,14},p+Point{0,14},c,1);
		}
	}
}
void nebula(Canvas& g) {
	g.filter([](double x,double y,Color) {
		double n=fbm(x*.002,y*.003,8);
		double d=y-511-218*sin(x*.003)-n*340;
		double fog=fbm(x*.009,d*.008,6);
		double cloud=exp(-sq(d/247.))*(.66+fog*.71);
		Color c=mix(0x090927,0x4c2066,.34+.54*n);
		c=mix(c,x>0?0xca3a98:0x007ba1,cloud);
		return mix(c,0xffd2b2,sq(cloud)*.42);
	});
	stars(g,713,4700);
	for (int s:{-1,1}) {
		Point p{s*1438,516+s*47};
		double radius=s>0?114:166;
		g.glow(p,490,Color(s>0?0xfd5d8c:0x11ffc6,.59));
		g.shade(oval(p,radius,radius),p+Point{-radius,-radius},p+Point{radius,radius},
			{0xffe382,s>0?0xbb3374:0x009493,0x241849,0x100e32});
		g.local(p,s*.45);
		for (int i=0;i<9;i++) {
			double k=1+i*.037;
			g.stroke(Path({-radius*1.84*k,0}).c({-radius*1.84*k,74*k},{radius*1.84*k,74*k},{radius*1.84*k,0}),
				Color(0xffebaf,i%4?.33:.82),i%4?1:3);
		}
		g.restore();
	}
	for (int j=0;j<34;j++) {
		Path strand;
		for (double x=-2200;x<=2200;x+=12) {
			double y=560+318*sin(x*.004+.007*j)+77*cos(.006*x+.09*j)+j*3;
			if (x==-2200) strand.move({x,y}); else strand.line({x,y});
		}
		g.stroke(strand,Color(0x7dfde1,.21),1.3);
	}
	g.glow({-47,440},600,Color(0x32cbc8,.47));
	g.patina(.67);
}

// Engraved flippers pivot at the shoulder with a lag on the return stroke.
void paddle(Canvas& g,Point p,double angle,double sx,double sy) {
	g.local(p,angle,sx,sy);
	Path fin=Path({0,0}).c({100,-42},{252,164},{219,296}).q({214,321},{184,280})
		.c({96,166},{-56,160},{0,0}).close();
	g.shade(fin,{56,18},{178,275},{0x06152e,0x087384,0x15b6ab,0x123554});
	g.stroke(fin,0x77fae1,5);
	g.clip(fin);
	Random r{87};
	for (int j=0;j<23;j++) for (int k=0;k<8;k++) {
		Point p{j*8+k*21-57+(j%2)*8,j*13};
		g.dot(p,r(5,10),Color(0x022849,.82),.72);
		g.dot(p-Point{1,3},2,0x6dfddd);
	}
	g.restore(); g.restore();
}

void swim(Canvas& g,double t) {
	Random r{333};
	for (int i=0;i<162;i++) {
		double x=r(-2150,2150);
		Point p{x+64*cos(t+i),500+314*sin(x*.004+.007*i)+61*cos(.006*x+.09*i)+71*sin(t+i)};
		double a=sq(sin(t*2+i));
		g.glow(p,19,Color(0xffa761,a));
		g.dot(p,r(1.5,4),Color(0xfffbc2,a));
	}
	g.local({-38,467+14*sin(t*2)},-.079+.024*cos(t*2),.946,.946);
	paddle(g,{263,-20},-.57+.15*sin(2*t),.68,-.72);
	paddle(g,{-289,39},.41+.15*sin(t*2),-.47,.65);
	// Tapered neck, hooked beak, brow and plated jaw.
	Path head=Path({123,29}).q({305,67},{397,-34}).c({509,-182},{699,-49},{622,51})
		.q({613,36},{590,47}).c({492,156},{332,80},{186,166}).close();
	g.shade(head,{490,-96},{540,128},{0x74e8bc,0x087b85,0x123454,0x78f5da});
	g.stroke(head,0x91fdeb,5);
	g.clip(head);
	for (int i=0;i<260;i++) {
		Point p{r(282,641),r(-104,134)};
		if (hypot(p.x-536,p.y+23)>55) g.dot(p,r(2,11),Color(0x061538,.44),.72);
	}
	g.restore();
	g.stroke(Path({468,45}).q({517,66},{585,33}).q({607,22},{622,51}),0x0b223d,5);
	g.dot({613,-4},5,0x0b223d);
	g.dot({528,-28},39,0x063550);
	g.dot({528,-28},28,0xffae41);
	g.dot({531,-28},21,0x100b30);
	g.dot({542,-37},8,0xfffdeb);
	g.dot({521,-20},4,0xa8ffff);
	g.stroke(Path({474,-51}).q({519,-96},{572,-49}),0xbaffce,5);
	g.shade(oval({-52,71},384,122),{0,24},{0,194},{0xf3d381,0xf8c974,0x235578});
	paddle(g,{-318,47},-.34+.13*sin(t*2+.86),-.67,.68);
	paddle(g,{213,99},.58+.17*sin(t*2-.82),.93,.89);
	// Three nested bands of shell scutes, each with a copper lip.
	g.local({-46,-32},0,1,.64);
	for (int band=0;band<3;band++) {
		double outer=411-band*73, inner=outer-75, step=tau/(26-band*4);
		for (int j=0;j<26-band*4;j++) {
			double a=(j+band*.35)*step;
			Path scute=Path(polar(inner,a)).line(polar(outer-9,a))
				.q(polar(outer+14,a+step*.5),polar(outer-9,a+step))
				.line(polar(inner,a+step)).close();
			Color hue=mix(0x10f6bf,0xdf3db7,.5+.5*cos(a*3+band));
			g.shade(scute,polar(inner,a),polar(outer,a),{0x0b1235,hue.light(.57),0x131741});
			g.stroke(scute,0xfcb968,4);
			g.dot(polar(outer-37,a+.5*step),8,hue);
		}
	}
	g.dot({},199,0x0c123f);
	g.stroke(oval({},198,198),0xffd68c,7);
	for (int j=0;j<13;j++) {
		Path coil({0,0});
		for (int k=1;k<=160;k++) {
			double u=k/160.;
			coil.line(polar(u*193,12*sqrt(u)+j*tau/13-t));
		}
		g.stroke(coil,mix(0x34fdda,0xef78fe,.5+.5*sin(j+t)),5);
	}
	g.glow({},125,0x73fcfe);
	g.dot({},27,0xfffdcf);
	g.restore(); g.restore();
}

// Height field in azimuthal coordinates. Randomized, non-repeating craters
// have a depressed floor, raised rim, central uplift and broken ejecta rays.
double regolith(double x,double y) {
	double h=fbm(x*18,y*18,7)*.0076;
	for (double cell:{.29,.114,.047,.016}) {
		double u=x/cell, v=y/cell;
		uint32_t id=uint32_t(int(floor(u)))+uint32_t(int(floor(v)))*32603;
		Random r{hash(id)};
		double dx=fract(u)-r(.4,.6),dy=fract(v)-r(.4,.6), radius=r(.04,.34);
		double d=hypot(dx,dy)/radius;
		if (d<1.22) {
			double lip=exp(-sq((d-.9)*9));
			h+=radius*cell*(.18*lip-.25*smooth((.89-d)*3.5)+.089*exp(-sq(d*9)));
		}
	}
	return h;
}
void moon(Canvas& g) {
	g.sky({0x030409,0x101a26,0x26374a});
	stars(g,9845,2950);
	g.glow({-219,322},659,Color(0x83aeda,.45));
	g.filter([](double x,double y,Color c) {
		double u=x/365.,v=(y-499)/365., q=u*u+v*v;
		if (q>1) return c;
		double z=sqrt(1-q);
		double a=u*(1.48-.48*z), b=v*(1.48-.48*z);
		double slope=(regolith(a-.002,b-.001)-regolith(a+.002,b+.001))/.0045;
		double shadow=(regolith(a-.013,b-.005)-regolith(a,b))/.018;
		double base=-.91*u-.34*v+.26*z;
		double light=sat(base+slope*.59-shadow*.29)*smooth((base+.09)*9);
		double mare=fbm(a*2.5+57,b*2.5,5)+fbm(a*11,b*11)*.14;
		Color tint=mix(0xfff6e7,0x747784,smooth((mare-.02)*5));
		tint=tint.light(1+.25*fbm(a*37,b*37));
		return mix(0x0d1423,tint,.038+.97*sqrt(light));
	});
	Random r{932};
	for (int s:{-1,1}) {
		for (int i=0;i<3;i++) {
			Path ridge({s*2400,1100});
			for (double x=2300;x>=-300;x-=3) {
				double y=977-x*(.25-i*.044)+164*fbm(x*.003,i*43+s,7)+i*57;
				ridge.line({s*x,y});
			}
			g.shade(ridge.line({0,1100}),{0,390},{0,990},{mix(0x6a8299,0x0b1222,i*.39),0x090e1c});
		}
		for (int i=0;i<420;i++) {
			double x=r(386,2200), y=1045-x*.27+r(-14,14);
			g.dot({x*s,y},r(.5,2.6),Color(0xfdcd85,r(.28,1)));
		}
	}
	g.patina(.41);
}
void transit(Canvas& g,double t) {
	Random r{563};
	for (int j=0;j<130;j++) {
		Point p{r(-2120,2120),r(80,713)};
		if (hypot(p.x,p.y-499)<380) continue;
		double a=sq(sin(t*(j%3+1)+j));
		g.glow(p,13,Color(0xe2f3ff,a));
		g.dot(p,2.1,Color(0xf9fcff,a));
	}
	for (int i=0;i<7;i++) {
		double u=fract(t/tau+i*.382);
		Point p{-2270+4540*u,560-395*u+167*sin(i*3.83)};
		g.line(p-Point{74,-6.45},p,Color(0xaee2ff,.43),1.4);
		g.dot(p,3,0xfff7ca);
		g.glow(p,24,Color(0x98dafe,.85));
	}
	// An amber research satellite crosses the terminator.
	g.local({-2410+4820*fract(t/tau+.49),487+162*sin(t+.14)},-.29+.23*cos(t));
	for (int s:{-1,1}) {
		g.local({s*16,0},0,s,1);
		g.rect(0,-13,67,26,0x080e17);
		for (int i=0;i<6;i++) g.rect(3+10*i,-11,9,22,0x2d4364);
		g.line({0,-13},{67,-13},0x94c4d1,2);
		g.restore();
	}
	g.fill(box(-17,-19,34,38,6),0x0c1120);
	g.rect(-15,-14,24,26,0xb16329);
	g.stroke(arc({0,-27},17,0,pi),0xe3c690,4);
	g.line({0,-25},{0,-48},0x080e17,3);
	g.glow({0,-48},12,Color(0xff5444,sq(sin(12*t))));
	g.restore();
}
} // namespace art
