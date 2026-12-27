#pragma once
#include "Canvas.h"
namespace art {

double wire(double x) { return 371-.042*x-.000009*x*x; }
void summit(Canvas& g) {
	g.sky({0x613f77,0xe28694,0xffcead,0xd8d9e7,0x59689a});
	g.glow({-316,230},771,Color(0xffb061,.63));
	g.dot({-316,230},96,0xfff9c9);
	Random r{627};
	// Broken snow ribs run down the fall line on both sides of each ridge.
	g.filter([](double x,double y,Color c) {
		for (int j=0;j<3;j++) {
			double s=x+j*478;
			double n=fbm(s*.005,j*7,7);
			double top=254+j*142+152*sin(.0046*s)+n*216;
			if (y<top) continue;
			double a=x*.0046+j*2.2;
			double wash=fbm((s+y*.53)*.016,y*.0026,6);
			double sun=cos(a)+wash*1.79+.4*n;
			double snow=smooth((.23+fbm((x+y*.36)*.023,y*.011,5)-.45*(y-top)/503)*7);
			Color rock=mix(0x262a58,0xba667a,smooth(sun*4));
			Color ice=mix(0x979ad2,0xffe3d1,smooth(sun*3));
			c=mix(mix(rock,ice,snow),0xfab9ca,.6*smooth((y-top)/421));
		}
		return c;
	});
	for (int layer=0;layer<4;layer++) {
		Color c=mix(0x70668e,0x080f29,layer*.32);
		for (double x=-2190;x<2200;x+=r(4,16)) {
			double y=719+119*layer+103*sin(x*.003+layer*2.4)+63*noise(x*.009,layer);
			double h=r(21,79)*(1+layer*.7);
			g.rect(x-9,y,23,650,c);
			g.line({x,y+9},{x,y-h},c,4);
			for (int j=0;j<8;j++) {
				double yy=y-h+h*j*.114,w=(j+2)*h*.023;
				g.fill({{x-w,yy+h*.23},{x,yy},{x+w,yy+h*.23},{x,yy+h*.18}},c);
				g.line({x,yy},{x-w,yy+h*.2},Color(0xf6deec,.56),1.8);
			}
		}
	}
	Path cable({-2200,wire(-2200)});
	for (int x=-2190;x<=2200;x+=10) cable.line({x,wire(x)});
	g.stroke(cable,0x1b102a,5);
	g.local({0,-16});
	g.stroke(cable,0x1b102a,2);
	g.restore();
	g.patina(.94);
}
void gondolas(Canvas& g,double t) {
	for (int j=0;j<5;j++) {
		double x=4850*(fract(t/tau+.5+j*.2)-.5);
		g.local({x,wire(x)},.034*sin(t*6+j));
		g.stroke({{-17,0},{-6,0},{11,77},{0,92}},0x11152c,10);
		g.stroke({{-22,-16},{-32,0},{31,0},{21,-16}},0x15172f,6);
		g.fill(box(-87,84,174,19,7),0x1d1830);
		g.shade(box(-111,100,222,152,41),{0,100},{0,252},{0xff9e59,0xf22d23,0x8a1c33,0x431832});
		g.fill(box(-102,115,204,87,26),0x211e36);
		for (int k=0;k<4;k++) {
			double dx=-96+49*k;
			g.shade(box(dx,122,43,72,9),{dx,123},{dx+34,192},{0x424262,0xe8a1ab,0x472b4c});
			g.line({dx+9,159},{dx+26,130},Color(0xffeded,.52),4);
		}
		g.rect(-97,215,194,6,0xfec065);
		g.dot({0,235},6,0xfff9b1);
		g.glow({0,235},49,Color(0xff9546,.71));
		g.restore();
	}
	Random r{616};
	for (int i=0;i<750;i++) {
		double x=r(-2140,2140), y=1070*fract(r()+(1+i%2)*t/tau)-32;
		g.dot({x+28*cos(t*3+i),y},r(.9,3.8),Color(0xfff6ff,r(.33,.87)));
	}
}

void headland(Canvas& g) {
	Random r{742};
	g.sky({0x0c1636,0x1f3961,0x4388a4,0xf09580,0xffb184});
	g.glow({-1267,379},514,Color(0xffdda6,.42));
	g.dot({-1267,379},99,0xfff5cc);
	for (int j=0;j<1566;j++) g.dot({r(-2200,2200),r(0,655)},r(.33,2.1),Color(0xfffbe6,r(.13,.86)));
	for (int j=0;j<41;j++) {
		double x=r(-2320,2080),y=r(403,623),s=r(.44,1.77);
		g.local({x,y},0,s,s);
		g.fill(Path({-267,4}).q({-133,-17},{-95,-17}).q({-7,-82},{90,-23}).q({154,-13},{267,4}),
			Color(0x263756,.34));
		g.restore();
	}
	g.shade(box(-2200,643,4400,400),{0,643},{0,982},{0x31637d,0x123354,0x07172f});
	for (int i=0;i<5200;i++) {
		double x=r(-2200,2200), y=r(644,999);
		Color c=abs(x+1267)<r(49,184)?0xffe0ba:0x85aabb;
		g.rect(x,y,r(1,139),r(.4,4),c.alpha(r(.05,.64)));
	}
	for (int i=-4;i<=4;i++) {
		double x=i*508;
		g.local({x,i==0?907:r(699,946)},0,i==0?1.37:.58,i==0?1.07:.61);
		for (int j=0;j<31;j++) {
			double dx=r(-340,340), y=-213+abs(dx)*.57+r(-48,27);
			Path rock{{dx-133,32},{dx-62,y+27},{dx+22,y},{dx+97,y+50},{dx+148,19}};
			g.shade(rock,{dx-82,y},{dx+87,y+32},{0x415172,0x172440,0x080e23});
			g.fill({{dx-67,y+39},{dx-61,y+28},{dx+22,y},{dx-9,y+23}},0x8c7b86);
		}
		g.restore();
	}
	// Shelf and stone foundation beneath the keeper's cottage.
	g.fill({{-324,790},{-271,691},{37,680},{162,754},{-121,861}},0x152039);
	g.fill({{-324,790},{-271,691},{37,680},{-164,725}},0x6c6375);
	g.rect(-273,693,197,13,0x372e42);
	// Tapered masonry tower with two vermilion bands.
	Path tower{{-104,714},{-47,339},{52,339},{112,714}};
	g.clip(tower);
	g.ramp({-71,350},{92,381},{0xffefd0,0xe9ceb0,0x424362});
	for (int j=0;j<2;j++) {
		g.shade(box(-124,427+j*147,249,65),{-84,0},{67,0},{0xff6345,0x8a2738,0x381c32});
	}
	for (int j=0;j<5;j++) g.fill(box(-12,392+j*69,17,34,7),0x151731);
	g.restore();
	g.rect(-76,328,152,21,0x0b142b);
	g.rect(-43,242,86,86,0xffd881);
	g.fill({{-68,246},{0,184},{68,246}},0x10172d);
	g.line({0,172},{0,219},0x12172d,4);
	for (int s:{-1,1}) g.rect(s*41-6,239,12,96,0x121a37);
	for (int j=-6;j<=6;j++) g.line({j*12,303},{j*12,328},0x172039,3);
	g.rect(-77,300,154,5,0x172039);
	g.rect(-263,608,175,94,0xa78b81);
	g.fill({{-283,621},{-217,561},{-94,561},{-68,621}},0x74263b);
	for (int i=0;i<4;i++) g.rect(-254+i*41,634,24,34,0xffbe5a);
	g.glow({-203,646},107,Color(0xffb148,.61));
	g.patina(1.36);
}
void flash(Canvas& g,double t) {
	double a=3*t+.57;
	double x=3210*cos(a);
	g.fill({{0,265},{x,265-164*abs(cos(a))},{x,292+393*abs(cos(a))},{0,292}},
		Color(0xffedb0,.23*abs(cos(a))));
	g.glow({0,277},259,Color(0xffb55f,.56+.44*pow(sin(a),8)));
	g.glow({0,277},92,0xfff8ce);
	for (int i=0;i<22;i++) {
		double x=i*243-2310+69*cos(t+i),y=449+74*sin(i)+27*sin(2*t+i);
		if (abs(i*243-2310)<205) continue;
		double h=16*sin(8*t+i);
		g.stroke(Path({x-27,y+h}).q({x-11,y-8},{x,y}).q({x+11,y-8},{x+27,y+h}),0x10172d,3);
	}
	Random r{214};
	for (int i=0;i<192;i++) {
		double u=fract(t*3/tau+r());
		double x=r(-2150,2150)+u*53,y=r(889,992)+9*cos(t*4+i);
		g.line({x,y},{x+r(19,96),y},Color(0xa6cde1,.67*sin(pi*u)),2);
	}
}

void paper(Canvas& g) {
	g.sky({0xf4cabb,0xffe8cb,0xffefcf,0xb7dad5,0x6caeac});
	g.dot({121,331},214,0xe84f49);
	// Gilded filigree and layers of deckled paper.
	Random r{519};
	for (int i=0;i<88;i++) {
		double x=r(-2200,2200), y=r(60,492);
		if (abs(x)<382) continue;
		for (int j=0;j<6;j++) {
			double w=176+j*17;
			g.stroke(Path({x-w,y+j*9}).q({x-15,y+j*9-86},{x+w,y+j*9}),Color(0xc8924d,.47),1.6);
		}
	}
	for (int j=0;j<10;j++) {
		Path sea({-2240,1090});
		for (double x=-2200;x<=2200;x+=4) {
			double y=418+j*65+66*sin(x*.006+j)*cos(x*.002+j)+37*sin(x*.011-j)+r(-2,2);
			sea.line({x,y});
		}
		sea.line({2300,1080});
		Color c=mix(0x82c9be,0x0c3256,j*.104);
		g.shade(sea,{0,389+j*65},{0,531+j*65},{c.light(1.29),c,c.light(.66)});
		g.stroke(sea,0xfee2ac,3);
	}
	g.patina(1.68);
}

void origami(Canvas& g,double t) {
	for (int i=-4;i<=4;i++) {
		double x=488*i+54*sin(t+i), y=627+115*sin(i*5)+18*cos(3*t+i*2.68);
		double scale=i==0?1.22:.57+.21*cos(4*i);
		g.dot({x,y+59*scale},201*scale,Color(0x042b3f,.53),.1);
		g.local({x,y},.101*sin(t*3+i),scale,scale);
		g.fill({{-206,-58},{4,-3},{195,-68},{136,49},{-119,53}},0xa1593f);
		g.shade({{-116,25},{0,-172},{131,32}},{0,-139},{12,8},{0xffffdb,0xe2b78b});
		g.fill({{1,-172},{39,18},{-112,43}},0xfffaed);
		g.fill({{-206,-58},{137,51},{-129,59}},0xfdc857);
		g.fill({{194,-67},{136,54},{-129,59}},0xf66637);
		g.line({-126,59},{193,-67},0xffe592,3);
		g.restore();
	}
	for (int i=-7;i<=7;i++) {
		double x=i*303+137*cos(t+i),y=351+61*sin(i*4)+35*sin(2*t+i);
		double s=.46+.27*cos(i*3.83);
		if (i==0) { x=-171+53*sin(t); y=289+37*sin(t*2); s=1.1; }
		g.local({x,y},-.24,s,s);
		double h=133*sin(t*4+i);
		g.fill({{-44,18},{-84,-77-h*.5},{53,14}},0x7696ae);
		g.fill({{-196,22},{-21,-27},{72,1},{103,-66},{141,-47},{108,-46},{53,42}},0xfffbee);
		g.fill({{11,28},{-77,-31-h},{62,0}},0xb82d39);
		g.fill({{11,28},{-77,-31-h},{-26,14}},0xfb614a);
		g.fill({{141,-47},{109,-46},{103,-66}},0x182c45);
		g.line({-168,21},{32,28},0xb39070,3);
		g.restore();
	}
}
} // namespace art
