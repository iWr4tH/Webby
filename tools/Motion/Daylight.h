#pragma once
#include "Canvas.h"
namespace art {

// Sunlit downs. Long shadows from the next ridge trace the contours of the field.
inline double crest(double x) {
	return 584+75*sin(.0031*x+.68)+56*sin(.00145*x-.58)+10*sin(.008*x);
}
void meadow(Canvas& g) {
	g.sky({0x084aa3,0x118fe3,0x68c9f4,0xd6f2ee,0xfff9e2});
	g.glow({-530,190},680,Color(0xfff9be,.48));
	g.filter([](double x,double y,Color c) {
		if (y < 490) {
			double w = fbm(x*.004,y*.014), wisps = fbm(x*.002,(y+x*.075)*.034,6);
			return mix(c,0xfffcea,.44*smooth((w+wisps*.56-.13)*2.7));
		}
		return c;
	});
	Random r{408};
	for (int j=0;j<4;j++) {
		Path ridge({-2200,1000});
		for (double x=-2200;x<=2200;x+=3) {
			double y=487+j*34+27*sin(x*.004+2*j)+55*fbm(x/260.,j*125.,7);
			ridge.line({x,y});
		}
		g.fill(ridge.line({2200,1000}),mix(0xb5d9ce,0x437765,j*.32));
	}
	g.filter([](double x,double y,Color c) {
		double d = y-crest(x);
		if (d < -4) return c;
		double rough = fbm(x*.08,y*.38,4);
		if (d < 4*rough) return c;
		double field = fbm(x*.005,(y-.6*crest(x))*.022,6);
		double sun = .45+.44*cos(x*.0045+d*.011) +.21*sin(.012*x-.02*d)+field*.32;
		Color grass = mix(0x328134,0xbddf42,sun);
		grass = mix(grass,0xf3f259,.37*exp(-std::max(0.,d)*.014));
		grass = mix(grass,0x154931,.65*smooth(d/500));
		return grass.light(1+rough*.18+field*.18);
	});
	for (int i=0;i<67000;i++) {
		double x=r(-2160,2160), y=r(crest(x),1030), h=(y-crest(x))*.043+1;
		g.line({x,y},{x+r(-.21,.49)*h,y-r(.24,1)*h},Color(r()<.5?0xfdfa70:0x0c541f,r(.07,.32)),r(.4,1.8));
	}
	// Small clumps of oxeye daisies, with isolated poppies to pick out scale.
	for (int i=0;i<165;i++) {
		double x=r(-2160,2160), y=r(crest(x)+35,1030);
		for (int j=0;j<15;j++) {
			Point p{x+r(-50,50),y+r(-12,12)};
			double size = r(.6,1.9)*(y-crest(x))/140;
			g.dot(p,size,i%6 ? 0xfff9da:0xf46039,.57);
			g.dot(p,size*.35,0xffbc23);
		}
	}
	g.patina();
}

// A bank of scalloped vapor with a flat base and sunlit ridges.
void cumulus(Canvas& g,Point p,double scale,uint32_t seed,Color shadow,Color light) {
	Random r{seed};
	g.local(p,0,scale,scale);
	for (int i=0;i<48;i++) {
		double x=r(-176,176), k=1-sq(x/185), h=r(25,84)*k, rad=r(20,66)*(.41+.59*k);
		double y=-h-rad*.35+i*.72;
		g.shade(oval({x,y},rad*1.3,rad),{x-rad*.28,y-rad},{x,y+rad*.7},
			{light,mix(light,shadow,r(.05,.6)),shadow});
	}
	g.glow({0,6},287,shadow,.17);
	g.restore();
}
void breeze(Canvas& g,double t) {
	Random r{2514};
	for (int i=0;i<15;i++) {
		double x=i*319-2235+r(-50,50)+34*sin(t+i*.7);
		double y=340+87*sin(i*1.6)+5*cos(t+i);
		cumulus(g,{x,y},r(.33,1.05),i*317,0xc4e5f6,0xfffefa);
	}
	// Flock riding a thermal, bank and wing angle independent of translation.
	for (int i=0;i<9;i++) {
		double a=t+i*.44;
		g.local({210+180*cos(a)+i*13,248+45*sin(a)+i*5},.24*cos(a),cos(a)*.6+.8,.8);
		double h=-7+6*sin(12*t+i);
		g.stroke(Path({-16,h}).q({-7,h-2},{0,1}).q({7,h-2},{16,h}),0x1c4662,1.9);
		g.restore();
	}
	for (int i=0;i<1360;i++) {
		double x=r(-2150,2150), y=r(804,1060), h=r(16,78)*(y-740)/222;
		double bend=.31+.28*sin(t*4+x*.014)+.16*cos(t*2+x*.026+y)+r(-.25,.25);
		Point tip{x+h*bend,y-h};
		g.fill(Path({x-1.7,y}).q({x,y-h*.6},tip).q({x+4,y-h*.55},{x+1.7,y}),
			Color(i%3?0xb9df49:0x307629,.76));
		if (i%5==0) g.line(tip,tip+Point{h*bend*.26,-h*.2},0xf9dc71,2.5);
	}
}

// Tall clouds. Erode a density field at several scales and look towards the
// light for self-shadow. A second, low bank cuts across the foot of the towers.
double vapor(double x,double y) {
	double top=420.-342*exp(-sq((x+178)/292))-375*exp(-sq((x-1340)/364))
		-273*exp(-sq((x+1530)/270))-100*cos(x*.009);
	double d=(y-top)/420.;
	double n=fbm(x*.004,y*.004,7);
	return std::min(d,.58)+n*.83+fbm(.012*x+n,.012*y+n,5)*.27;
}
void thermals(Canvas& g) {
	g.sky({0x145488,0x5f9bbf,0xffcf98,0xff9776,0x976897});
	g.glow({540,558},1000,Color(0xffdd93,.85));
	g.dot({540,558},76,0xfff9d2);
	g.filter([](double x,double y,Color sky) {
		double d=vapor(x,y);
		Color c=sky;
		if (d>0) {
			double rim=(d-vapor(x+16,y-12))*1.75+(d-vapor(x+80,y-39))*.82;
			double sun=.45+rim+.29*sin(x*.009+.3)-y*.00048;
			Color cloud=mix(0x505486,0xde91a1,sun*1.7+.24);
			cloud=mix(cloud,0xffc58d,sun*1.7);
			cloud=mix(cloud,0xfff9db,sun*1.65-.49+exp(-d*10)*.58);
			c=mix(c,cloud,smooth(d*29));
		}
		double bank=fbm(x*.004,y*.008,7)+(y-770)*.005;
		if (bank>0) {
			double edge=bank-fbm((x+10)*.004,(y-6)*.008,6)-(y-776)*.005;
			c=mix(c,mix(0x56477d,0xffbda1,edge*2.5+.6-bank*.5),smooth(bank*13));
		}
		return c;
	});
	g.glow({530,531},470,Color(0xffe399,.54));
	g.patina(.62);
}
void balloons(Canvas& g,double t) {
	Random r{239};
	for (int i=0;i<26;i++) {
		double a=i*2.13;
		double x=-2200+i*173+r(-60,60), y=r(368,772), s=r(.09,.32);
		if (i==14 || i==3 || i==21) continue;
		if (i==13) { x=154; y=482; s=.96; }
		if (i==4 || i==22) { s=.61; y=601; }
		g.local({x+46*sin(t+a),y+18*sin(2*t+a)},.054*sin(t*3+a),s,s);
		for (int j=-3;j<=3;j++) g.line({j*18,48},{j*4,151},0x3c2940,1.1);
		for (int j=-6;j<6;j++) {
			double u=sin(j*pi/12), v=sin((j+1)*pi/12);
			auto panel=Path({0,-116}).c({117*u,-115},{161*u,-2},{23*u,114})
				.line({23*v,114}).c({161*v,-2},{117*v,-115},{0,-116});
			Color color = (j+12)%4 < 2 ? Color(0xf44729):Color(0xffdb86);
			if (i%3==0) color=j%2?0x19677d:0xfbd580;
			g.shade(panel,{-65,-90},{16,109},{color.light(.9),color,color.light(.5)});
			g.stroke(panel,Color(0x451431,.58),.85);
		}
		g.fill(box(-15,143,30,19,4),0x40253c);
		g.line({-16,145},{16,145},0xc77848,3);
		g.glow({0,106},54,Color(0xffbc33,.6*pow(.5+.5*cos(5*t+i),9)));
		g.restore();
	}
	for (int i=0;i<46;i++) {
		double x=r(-2260,2260), y=r(598,883);
		g.glow({x+71*sin(t+i),y},r(80,320),Color(0xffd2ba,.18),.085);
	}
}

void blade(Canvas& g,Point p,double angle,double size,Color base) {
	g.local(p,angle,size,size);
	Path leaf=Path({0,0}).c({-62,-13},{-46,-137},{6,-182}).c({52,-97},{70,-18},{0,0});
	g.shade(leaf,{-41,-96},{42,-89},{base.light(.65),base.light(1.45),base});
	g.clip(leaf);
	for (int j=0;j<15;j++) {
		double y=-j*11;
		for (int s:{-1,1}) {
			g.stroke(Path({-y*.027,y}).q({s*23,y-9},{s*49,y-43}),base.light(2).alpha(.58),1.3);
		}
	}
	g.restore();
	g.line({0,19},{5,-170},base.light(2),2);
	g.restore();
}

// Shift the two satellite cascades clear of the center seams.
Point waterfall(int i) {
	return {i*1160+94*sin(i*2.1),410+92*sin(i*3.9)};
}

void rainforest(Canvas& g) {
	g.sky({0xe1f7cf,0xbce7bc,0x5aba97,0x0e766a,0x032a39});
	Random r{357};
	for (int layer=0;layer<6;layer++) {
		Color c=mix(0x95d7ac,0x05363b,layer*.19);
		for (double x=-2200;x<2200;x+=8) {
			double y=219+layer*95+120*sin(x*.004+layer*2)+148*fbm(x*.007,layer*462)+90*cos(x*.005);
			g.rect(x,y,10,990,c);
			for (int k=0;k<5;k++) {
				Point p{x+r(-18,18),y-r(4,75)};
				g.line(p,{x,y+45},c,2);
				g.dot(p,r(6,35),c.light(r(.96,1.06)),.71);
			}
		}
		g.glow({-200,342},1300,Color(0xd9ffaa,.16));
	}
	for (int i=-2;i<=2;i++) {
		auto [x,y]=waterfall(i);
		g.glow({x,y-10},580,Color(0xb3ffd8,.38));
		g.shade(box(x-143,y,286,812-y),{x-130,0},{x+140,0},{0x228d83,0xd0f1c7,0x6adbc4,0x137677});
		for (int k=0;k<125;k++) {
			double dx=r(-141,141);
			g.rect(x+dx,y,r(1,6),807-y,Color(0xebffdb,r(.18,.69)));
		}
		for (int s:{-1,1}) {
			for (int j=0;j<90;j++) {
				double w=r(27,143), xx=x+s*(r(128,412)+w*.57), yy=r(y-94,799);
				g.shade(Path{{xx-w,yy},{xx+w,yy-30},{xx+w*.86,890},{xx-w*.73,890}},
					{xx-w,yy},{xx+w,yy+36},{0x08363d,0x21605b,0x094548});
				for (int n=0;n<23;n++) {
					g.dot({xx+r(-w,w),yy+r(-26,18)},r(5,26),mix(0x156750,0x8fbe47,r()),.7);
				}
			}
		}
	}
	g.shade(box(-2200,784,4400,220),{0,784},{0,1020},{0x67ccb2,0x127070,0x04334b});
	for (int j=0;j<6000;j++) g.rect(r(-2170,2170),r(787,1000),r(2,79),r(.3,2.8),Color(0xb5edde,r(.02,.29)));
	for (int i=-2;i<=2;i++) {
		for (int j=0;j<50;j++) g.glow({waterfall(i).x+r(-175,175),r(742,793)},r(27,151),Color(0xc6ffe8,.26),.54);
	}
	for (int j=0;j<22;j++) {
		double x=r(-2240,2040);
		g.fill({{x,0},{x+157,0},{x-204,900},{x-510,900}},Color(0xfffbc3,r(.01,.1)));
	}
	for (int i=-2;i<=1;i++) {
		double x=i*1097+516;
		for (int j=0;j<3;j++) {
			double dx=r(-200,140), w=r(18,109);
			Path tree=Path({x+dx,1050}).c({x+dx+100,736},{x+dx-160,395},{x+dx-50,-90});
			g.stroke(tree,0x062532,w);
			g.stroke(tree,0x123d35,w*.66);
		}
		for (int j=0;j<17;j++) {
			double u=x+r(-290,290), h=r(175,735);
			g.stroke(Path({u,0}).q({u+25,h*.6},{u+2,h}),0x0b453a,3);
			for (int k=0;k<25;k++) blade(g,{u+6,r(0,h)},r(2.38,3.93),r(.09,.22),0x276045);
		}
		for (int k=0;k<2;k++) for (int j=0;j<108;j++) {
			double dx=r(-550,550), h=(1-abs(dx)/730);
			blade(g,{x+dx,k?1040:-23},(k?0:pi)+r(-1,1),r(.3,2.6)*h,mix(0x031b2c,0x248052,r()*h));
		}
	}
	g.patina(1.36);
}
void cascade(Canvas& g,double t) {
	Random r{178};
	for (int i=-2;i<=2;i++) {
		auto [x,y]=waterfall(i);
		for (int j=0;j<88;j++) {
			double u=fract(r()+5*t/tau), xx=x+r(-73,73), yy=y+(740-y)*u;
			g.line({xx,yy},{xx,yy+r(19,58)},Color(0xf8fff2,.57*sin(pi*u)),r(.8,3.9));
		}
		for (int j=0;j<8;j++) {
			double u=fract(r()+2*t/tau);
			g.stroke(oval({x+r(-95,95),799+r(0,42)},20+126*u,5+16*u),Color(0xefffdc,.56*sin(pi*u)),2.1);
		}
	}
	for (int i=0;i<160;i++) {
		double x=r(-2120,2120),y=r(155,864);
		Point p{x+29*sin(2*t+i),y+33*cos(t*3+i*1.73)};
		double a=sin(6*t+i)*.38+.59;
		g.glow(p,20,Color(0xffea5a,a*.54));
		g.dot(p,r(1.3,3),Color(0xffff8a,a));
		if (i%8==0) for (int s:{-1,1}) {
			g.local(p,.5*sin(t+i),s*(.69+.4*sin(t*29+i)),1);
			g.fill(Path({0,0}).q({23,-25},{18,-3}).q({13,13},{0,0}),0xff9e23);
			g.restore();
		}
	}
}
} // namespace art
