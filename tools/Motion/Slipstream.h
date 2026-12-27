#pragma once
#include "Canvas.h"
namespace art {

void alloy(Canvas& g,const Path& area,double y,double h) {
	g.shade(area,{0,y},{8,y+h},{0xffffff,0xb0c8df,0xf4fcff,0x566c83,0x192741,0x8a9bab});
	g.stroke(area,0x1a2d46,3.5);
}

void hub(Canvas& g,Point p,double radius) {
	g.local(p,0,radius*.0096,radius*.01);
	g.dot({},103,0x05071a);
	g.stroke(oval({},94,94),0x202239,7);
	g.shade(oval({},79,79),{-22,-81},{12,71},{0x97edff,0x172134,0xefd2ac});
	g.dot({},68,0x0f1325);
	g.dot({},55,0x455068);
	g.stroke(oval({},48,48),0x0e1323,3);
	g.fill(box(-53,-23,21,47,7),0xff4921);
	for (int i=0;i<11;i++) {
		g.local({},i*tau/11);
		g.shade({{13,3},{50,-13},{73,-12},{72,2},{58,-1},{19,15}},{22,0},{66,0},
			{0x101829,0x7b94a7,0xd2dced,0x47556d});
		g.dot({36,8},2.2,0x14172a);
		g.restore();
	}
	g.stroke(oval({},72,72),0xc1e2e9,2);
	g.dot({},23,0x222131);
	g.stroke(oval({},19,19),0xf37742,2);
	for (int i=0;i<5;i++) g.dot(polar(13,i*tau/5),2,0xedf8ef);
	g.restore();
}

void hangar(Canvas& g) {
	Random r{421};
	g.sky({0x160e26,0x24224b,0xad5778,0xff945f,0xedb69c});
	for (int i=0;i<4;i++) {
		Path hills({-2200,1000});
		for (double x=-2200;x<=2200;x+=3)
			hills.line({x,538+i*52+fbm(x*.004,i*38,7)*211+56*sin(x*.01+i)});
		g.fill(hills.line({2200,1000}),mix(0xb24e69,0x251939,i*.33));
	}
	// The gantries pick up a split reflection from the two time fields.
	for (int s:{-1,1}) {
		g.local({},0,s,1);
		Color field=s==1?0xff7842:0x19fffa;
		for (int i=0;i<6;i++) {
			double x=782+i*313, w=i%2?127:59;
			g.shade(box(x,0,w,796),{x,0},{x+w,0},{0x11132b,0x37304d,0x0c1227});
			for (int j=0;j<23;j++) g.rect(x,32*j,w,6,0x111327);
			g.rect(x+6,140,6,422,field);
			g.rect(x-12,582,w+24,218,0x0b1127);
			g.stroke({{x-137,0},{x+w*.5,268},{x+155,0}},0x0a1023,27);
		}
		for (int i=0;i<5;i++) {
			double y=40+i*14;
			g.stroke(Path({666,y}).q({1141,381},{1519,y}).q({1908,y+370},{2200,123}),0x140f24,4);
		}
		g.glow({1457,468},627,field.alpha(.47));
		g.restore();
	}
	Point portal{0,514};
	g.glow(portal,692,Color(0x3fd0ff,.51));
	for (int i=0;i<29;i++)
		g.stroke(oval(portal,432+i*3,432+i*3),i%6?Color(0x95e2ff,.19):Color(0xceffff,.89),2);
	for (int j=0;j<120;j++) {
		double a=j*tau/120;
		g.line(portal+polar(520,a),portal+polar(j%5?532:581,a),0xd5faff,2.7);
	}
	g.shade(box(-2200,753,4400,270),{0,753},{0,1000},{0x3e4560,0x12182f,0x08081d});
	for (int j=0;j<7;j++) g.rect(-2200,757+6*j*j,4400,2,0x19253e);
	for (int i=-24;i<=24;i++) {
		g.line({111*i,755},{198*i,1000},0x080f22,4);

		g.rect(110*i,756,89,3,i%2?0x3ebdff:0xfc703b);
	}
	g.glow({-230,806},1061,Color(0x0fcfee,.48),.17);
	g.glow({483,797},634,Color(0xff4842,.41),.21);
	for (int i=0;i<3000;i++)
		g.rect(r(-2160,2160),r(772,1000),r(1,142),r(.2,1.6),Color(0xc5def1,r(.02,.19)));

	g.dot({-31,787},705,Color(0x05071a,.85),.085);
	g.dot({0,818},611,Color(0x06071a,.54),.055);

	// Far door, narrow greenhouse and panoramic windshield.
	alloy(g,{{-109,399},{49,192},{301,232},{317,272},{112,436}},185,249);
	g.fill({{-73,374},{69,240},{268,259},{100,400}},0x172241);
	g.line({65,235},{268,259},0xff8d53,6);
	Path cabin=Path({-474,572}).line({-231,389}).q({-144,354},{84,389})
		.line({330,549}).line({236,685}).line({-263,692}).close();
	g.shade(cabin,{0,391},{0,680},{0x32526d,0x10152d,0x080a18});
	g.stroke(cabin,0xbed7e8,9);
	g.shade({{36,394},{88,393},{324,549},{243,563}}, {188,434},{144,544},
		{0x1e1f36,0xffb392,0x494665,0x142038});
	g.line({75,389},{313,539},0xffedd7,5);
	g.line({36,389},{246,563},0x6d829c,7);
	for (int j=0;j<2;j++) {
		g.local({-142+j*107,479-j*11});
		g.fill(box(0,0,63,89,19),0x100e1c);
		g.fill(Path({3,41}).q({-45,81},{18,171}).line({100,172}).line({56,71}),0x212b3d);
		g.stroke(Path({15,6}).q({-19,30},{12,143}),0xf76b3e,5);
		for (int i=0;i<7;i++) g.line({14,84+i*7},{57,84+i*7},0x415066,2);
		g.restore();
	}
	g.fill({{217,507},{244,521},{232,558},{186,571}},0x0a1127);
	for (int j=0;j<7;j++) g.rect(200+j*4,545-2*j,3,9,0x25ffe4);
	g.line({-183,418},{-170,507},0x030b1d,16);
	g.line({-177,431},{-169,491},0x426074,5);
	g.stroke(oval({166,551},14,42),0x687389,8);
	g.line({167,552},{260,580},0x363754,15);
	// Main sill, forged rear shoulder, and a wedge nose in slight perspective.
	Path body=Path({-616,554}).line({-307,434}).line({-220,402}).line({-167,592})
		.line({178,605}).line({240,545}).line({406,538}).line({623,594})
		.line({639,662}).line({606,725}).line({-503,745}).line({-606,691}).close();
	alloy(g,body,472,276);
	g.fill({{-592,660},{611,662},{609,726},{-561,737}},0x233044);
	g.line({-550,734},{584,727},0x99bdcd,7);
	g.line({-549,746},{572,738},0x0e0f23,13);
	g.shade({{405,542},{608,584},{630,633},{608,718},{526,729},{500,615}},
		{526,580},{530,725},{0xe8eff6,0xb6bcd2,0x18172b,0x040c1c,0x4e5470});
	g.fill({{527,607},{625,589},{637,616},{536,640}},0x080e1d);
	g.line({534,618},{624,601},0xfffbca,8);
	g.fill({{551,666},{629,641},{601,696},{545,712}},0x091224);
	for (int j=0;j<4;j++) g.line({554,676+j*9},{611,658+j*9},0x667082,2);
	g.fill({{-612,574},{-505,565},{-498,610},{-607,627}},0x191729);
	g.line({-604,588},{-516,584},0xff3043,10);
	g.fill({{-538,510},{-277,417},{-311,513}},0x19233a);
	for (int j=0;j<6;j++) g.line({-475+j*29,501},{-465+j*29,497-11*j},0x5c778f,8);
	for (Point p:{Point{-377,692},Point{363,698}}) {
		g.dot(p,119,0x0a1022);
		g.stroke(arc(p,121,pi-.17,tau+.13),0xbfd6e3,11);
		g.stroke(arc(p,124,pi+.21,pi*1.61),0xf3ffff,4);
		hub(g,p,106);
	}
	g.fill({{-262,519},{-212,460},{-164,588},{161,598},{234,550},{187,679},{-156,683}},0x0b1224);
	g.fill({{-197,649},{166,645},{183,679},{-156,683}},0x292945);
	g.line({-163,686},{177,683},0xff731e,5);
	for (int i=0;i<11;i++) g.line({-137+i*26,704},{-114+i*26,696},0x577284,3);
	// Near gull wing. A recessed glass section, edge strip and hydraulic struts.
	alloy(g,Path({-234,397}).line({-289,202}).q({-219,138},{-50,146})
		.line({154,196}).line({178,254}).line({30,391}).close(),157,253);
	g.fill({{-217,363},{-242,236},{-86,193},{141,232},{9,361}},0x12233a);
	g.shade({{-209,347},{-230,252},{-92,208},{108,236},{0,348}},{-218,235},{68,330},
		{0x2a636f,0x5a8598,0x0c172b,0x2c4155});
	g.line({-256,209},{-69,168},0xbaffff,7);
	g.line({-68,168},{130,210},0xfffcda,7);
	g.line({-224,387},{-278,238},0x1a2338,9);
	g.line({-231,434},{-272,288},0x080d20,10);
	g.line({-228,423},{-255,326},0xa2c3d5,4);
	g.fill(box(54,207,53,8,4),0x111328);
	g.patina(.47);
}
void jump(Canvas& g,double t) {
	for (int s:{-1,1}) {
		Color c=s<0?0x10faff:0xfd7540;
		double a=.6+.33*sin(3*t+s);
		for (int i=0;i<18;i++) {
			double u=fract(i/18.+t*3/tau);
			double y=293+i*26;
			g.line({s*(660+1360*u),y},{s*(695+1360*u+177*u),y},c.alpha(sin(pi*u)*.78),1+i%4);
		}
		g.glow({1480*s,798},632,c.alpha(.44*a),.21);
		g.glow({460*s,777},263,c.alpha(a),.16);
	}
	g.clip(box(-650,0,1300,510));
	for (int j=0;j<3;j++) {
		double angle=t*3+j*tau/3;
		auto ring=arc({0,514},484,angle,angle+.74);
		g.stroke(ring,Color(0x8eedff,.45),13);
		g.stroke(ring,0xe0ffff,3);
	}
	g.restore();
	g.glow({-569,594},146,Color(0xff1526,.78+.21*cos(t*4)),.55);
	g.glow({589,612},258,Color(0xb2f9ff,.78+.17*sin(t*4)),.25);
	g.line({539,618},{623,601},0xfffeea,6);
	for (int j=0;j<10;j++) g.rect(-136+j*30,679,23,4,Color(0xffca59,.54+.45*cos(t*7-j*.8)));
}
} // namespace art
