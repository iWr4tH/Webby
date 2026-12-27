#pragma once
#include "Canvas.h"
namespace art {

void district(Canvas& g) {
	Random r{734};
	g.sky({0x080e2d,0x4b246b,0xff6680,0xfc965f,0x272760});
	g.glow({74,391},614,Color(0xff7f4a,.92));
	for (int j=0;j<12;j++) {
		double y=231+j*20;
		double dx=sqrt(1-sq((y-335)/126))*127;
		g.rect(63-dx,y,dx*2,19-j*.91,0xffecc1);
	}
	for (int layer=0;layer<5;layer++) {
		double x=-2410;
		while (x<2180) {
			double w=r(.7,1.5)*(38+layer*37);
			double h=r(150,433)+layer*86;
			if (fabs(x+w*.5)<295) h*=.44;
			double y=934-h;
			Color c=mix(0x994681,0x050d22,.19+layer*.202);
			Color neon=r()<.49?0x0cf5fc:0xff227e;
			g.rect(x+w*.15,y-24,w*.69,53,c);
			g.line({x+w*.19,y-100},{x+w*.19,y},c,3);
			g.dot({x+w*.19,y-102},2.3,0xff5a51);
			g.shade(box(x,y,w,h+70),{x,y},{x+w,y},{c,c.light(1.72),c});
			g.rect(x,y,w*.27,h,c.light(.56));
			g.rect(x+w*.26,y,3,h,neon.alpha(.34));
			for (int j=0;j<12;j++) g.rect(x+w*.3+j*w*.056,y,1.4,h,c.light(2));
			int pitch=8+layer*3;
			for (double yy=y+9;yy<947;yy+=pitch) {
				if (r()<.21) continue;
				for (double xx=x+7;xx<x+w-pitch;xx+=pitch)
					g.rect(xx,yy,pitch*.68,r(2,7),mix(neon,0xffb469,r()).alpha(r(.06,.81)));
			}
			if (layer>=2) {
				double sx=x+w*.82,sy=y+30;
				g.line({x,y},{x+w,y},neon,3);
				g.glow({x+w*.6,y},w,neon.alpha(.33),.35);
				if (r()<.57) {
					g.fill(box(sx,sy,51,184,4),0x191433);
					g.stroke(box(sx,sy,51,184,4),neon,2);
					for (int j=0;j<4;j++) {
						double yy=sy+24+j*44;
						double a=r(-3,0), b=r(.4,3.7);
						if (j%3==1) {
							g.stroke({{sx+12,yy},{sx+26,yy-15},{sx+39,yy},{sx+26,yy+15},{sx+12,yy}},neon,3);
						} else {
							g.stroke(arc({sx+25,yy},13,a,b),neon,4);
							g.line({sx+12,yy-10},{sx+37,yy+9},neon,3);
						}
						g.glow({sx+26,yy},53,neon.alpha(.48));
					}
				}
			}
			x+=w+r(0,32);
		}
		g.glow({0,750},1770,Color(0x892ba2,.43),.29);
	}
	for (int s:{-1,1}) {
		// Sky needles with open, illuminated crowns.
		double x=s*421,y=221+s*56;
		g.shade({{x-73,909},{x-46,y},{x+47,y},{x+78,909}},{x-64,y},{x+55,y},
			{0x024b71,0x091533,0x391443,0x160f30});
		for (int j=-3;j<=3;j++) {
			g.line({x+13*j,y-110+26*abs(j)},{x+j*19,712},0x0b1235,8);
			g.line({x+13*j,y-84+26*abs(j)},{x+j*17,636},j%3?0x2a6183:0xff5388,2);
		}
		for (int j=0;j<9;j++) {
			g.stroke(oval({x,y+10*j},77-4*j,13),j%2?0xff3b86:0xffdaae,3);
		}
		g.glow({x,y+39},127,Color(0xf43283,.76));
	}
	for (int j=0;j<9;j++)
		g.stroke(Path({-2180,47+j*17}).q({-1430,733+j*12},{-605,-10}),0x100d21,1.8);
	g.glow({0,696},1760,Color(0x1dccee,.4),.16);
	g.rect(-2200,792,4400,38,0x050b1b);
	g.rect(-2200,803,4400,3,0x35bed8);
	for (int i=-10;i<=10;i++) {
		double x=i*237;
		g.fill({{x-71,825},{x+71,825},{x+29,867},{x+28,1000},{x-27,1000},{x-31,867}},0x070e21);
		for (int j=0;j<7;j++) g.rect(x-22+j*7,848,3,160,0x232049);
		g.glow({x,836},62,Color(0xff3045,.76));
	}
	for (int j=0;j<52;j++) {
		double x=r(-2200,2220),h=r(27,114);
		g.rect(x,1000-h,r(55,262),h,0x090920);
		g.rect(x,1000-h,33,4,0xf85979);
	}
	g.patina();
}
void nightTrain(Canvas& g,double t) {
	Random r{184};
	for (int i=0;i<30;i++) {
		double x=4700*fract(t/tau+r())-2350, y=r(302,668);
		if (i%2) x=-x;
		Color c=i%2?0xf73986:0x80fffb;
		g.line({x,y},{x+(i%2?52:-52),y},c.alpha(.56),2);
		g.glow({x,y},55,c.alpha(.62),.23);
		g.dot({x,y},3,0xfff6e7);
	}
	for (int train=0;train<2;train++) {
		double x=6900*fract(t/tau+.46+train*.5)-2240;
		for (int j=0;j<7;j++) {
			g.local({x-j*301,746});
			auto car=Path({-299,43}).line({-299,-9}).q({-296,-24},{-278,-25})
				.line({-52,-25}).q({-9,-12},{0,43}).close();
			g.shade(car,{0,-25},{0,42},{0xa35097,0x142048,0x0c122d,0x5a195a,0x10112a});
			for (int i=0;i<12;i++) g.fill(box(-284+20*i,-11,17,19,4),i%5?0x79d9e3:0xfde5b2);
			g.rect(-296,23,281,4,0xff3185);
			if (!j) {
				g.glow({-2,18},114,0x38fff8,.47);
				g.dot({-6,18},5,0xffffff);
			}
			g.restore();
		}
	}
}

// Defocused street viewed through the pane. Each lens has an inverted
// highlight from the sodium lamps below and a blue sky glint on the lower rim.
void droplet(Canvas& g,Point p,double radius,double length,Color tint) {
	g.local(p,0,radius,radius*length);
	Path lens=Path({0,-1.23}).c({.6,-1.23},{1.03,-.29},{.97,.3})
		.c({.87,1.4},{-.93,1.24},{-.99,.32}).q({-.91,-1.24},{0,-1.23});
	g.shade(lens,{0,-1},{.16,1},{tint.alpha(.83),Color(0x243940,.34),Color(0x021329,.82),Color(0x91e3f8,.37)});
	g.stroke(lens,Color(0x001725,.72),.085);
	g.stroke(Path({-.79,.53}).q({-.33,1.17},{.63,.73}),Color(0xd3f9ff,.74),.084);
	g.dot({-.25,-.74},.24,0xfff3dd,.45);
	g.dot({-.54,-.49},.087,0xffffff);
	g.restore();
}
void street(Canvas& g) {
	g.sky({0x071124,0x135372,0x37788d,0x092337,0x061627});
	Random r{1673};
	for (int j=0;j<18;j++) {
		double x=r(-2230,2230);
		Color c=j%3?0xff7023:0x32d4ff;
		g.glow({x,440},r(80,266),c.alpha(.61),3.8);
	}
	for (int j=0;j<49;j++) {
		double x=r(-2160,2160),y=r(218,684), rad=r(16,86);
		Color c=j%3==2?0xff4527:(j%3==1?0xffb74b:0x8beefe);
		for (int k=0;k<4;k++) {
			x+=r(-113,124); y+=r(-43,49);
			g.glow({x,y},rad*3,c.alpha(.55));
			g.dot({x,y},rad,c.alpha(.28));
			g.stroke(oval({x,y},rad,rad),c.alpha(.32),rad*.07);
			g.glow({x,975},rad*.99,c.alpha(.28),5);
		}
	}
	g.patina(.7);
	for (int i=0;i<5600;i++) {
		double x=r(-2140,2140), y=r(-10,1010), radius=1.3+pow(r(),5)*r(3,16);
		droplet(g,{x,y},radius,r(.8,1.49),sin(.005*x)>0?0xffbf75:0xb6dcff);
	}
}
void runnels(Canvas& g,double t) {
	Random r{884};
	for (int i=0;i<88;i++) {
		double u=fract(r()+t/tau*(1+i%3)),x=r(-2190,2190);
		double y=1530*(u-.023*sin(tau*u*5)*.96)-90;
		double rad=r(4,14);
		auto track=[=](double h) { return Point{x+6*sin(h*.021+i)+12*cos(h*.008),h}; };
		for (int k=0;k<52;k++) {
			double yy=y-k*7;
			g.line(track(yy),track(yy-7),Color(0xb6d5ec,.19*(1-k/52.)),rad*.84);
			g.line(track(yy)+Point{rad*.45,0},track(yy-7)+Point{rad*.45,0},Color(0x153043,.39*(1-k/52.)),2);
		}
		droplet(g,track(y),rad,1.47+.49*cos(t*7+i),0xffdfa3);
	}
}

void studio(Canvas& g) {
	g.sky({0x050613,0x161638,0x0d1233,0x020214});
	g.glow({0,621},1900,Color(0x452373,.5),.38);
	for (int j=0;j<29;j++) {
		double y=690+.39*j*j;
		g.line({-2200,y},{2200,y},Color(0x465d9d,.44),1.35);
	}
	for (int j=-48;j<=48;j++) g.line({37*j,689},{91*j,1000},0x1d2344,1.45);
	for (int j=-3;j<=3;j++) {
		Point p{j*720,649};
		for (int k=0;k<7;k++) g.stroke(arc(p,261+k*54,pi,tau),Color(0x8872ee,.19),1.7);
		for (int k=0;k<111;k++) {
			double a=pi+pi*k/110;
			g.line(p+polar(547,a),p+polar(k%5?554:565,a),0x494585,2);
		}
	}
	g.rect(-2200,656,4400,4,0x426099);
	g.patina(.42);
}
void equalizer(Canvas& g,double t) {
	for (int i=-77;i<=77;i++) {
		double x=i*28, f=i*.17;
		double beat=.5+.5*cos(11*t-f*1.2);
		double env=.51+.19*cos(f-3*t)+.12*sin(f*2+4*t)+.11*cos(f*3+8*t)+.084*sin(i*2+7*t);
		double height=(.73+.27*beat)*env*502;
		Color c=mix(0x05e8f6,0xfc2587,.5+.5*sin(i*.087+.1));
		Color top=mix(c,0xffde93,.43+env*.37);
		g.glow({x,631-height*.5},43,c.alpha(.3),height/44.);
		g.glow({x,686},25,c.alpha(.37),2+height*.011);
		for (int j=0;j<44;j++) {
			double a=smooth((height-j*12)/13);
			double y=637-j*12;
			Color light=mix(c,top,j/39.);
			g.fill(box(x-11,y,22,8,2),mix(0x1c1a39,light,a));
			if (j<29 && a>0) g.rect(x-10,672+j*11,20,7,light.alpha(a*.37*exp(-j*.13)));
		}
		double peak=599-height-32*(1-beat);
		g.glow({x,peak},21,top.alpha(.61));
		g.rect(x-11,peak,22,4,0xffeddb);
	}
	for (int i=0;i<8;i++) {
		Path wave;
		for (double x=-2200;x<=2200;x+=7) {
			double y=718+52*sin(x*.009+t*5+i*.15)*cos(x*.003-2*t)+15*sin(t*7+x*.019);
			if (x==-2200) wave.move({x,y}); else wave.line({x,y});
		}
		g.stroke(wave,Color(0x96fdff,.69-.07*i),1.5);
	}
}
} // namespace art
