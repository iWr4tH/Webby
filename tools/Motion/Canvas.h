// Quartz drawing tools for the offline illustrations. One unit = 1/1000 of
// frame height. x = 0 at center, y = 0 at top, positive angles clockwise.
#pragma once
#include <CoreGraphics/CoreGraphics.h>
#include <dispatch/dispatch.h>
#include <algorithm>
#include <cmath>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <vector>

namespace art {
constexpr double pi = 3.141592653589793, tau = 2*pi;
inline double sat(double t) { return std::clamp(t, 0., 1.); }
inline double smooth(double t) { t = sat(t); return t*t*(3-2*t); }
inline double fract(double t) { return t - floor(t); }
inline double sq(double x) { return x*x; }

struct Point {
	double x, y;
	Point() = default;
	template<typename X, typename Y> Point(X x, Y y): x(x), y(y) {}
	Point operator+(Point p) const { return {x+p.x,y+p.y}; }
	Point operator-(Point p) const { return {x-p.x,y-p.y}; }
	Point operator*(double s) const { return {x*s,y*s}; }
	operator CGPoint() const { return CGPointMake(x,y); }
};
inline Point polar(double r, double a) { return {r*cos(a), r*sin(a)}; }

struct Color {
	double r,g,b,a;
	Color(int rgb, double a = 1): r((rgb>>16)/255.), g(((rgb>>8)&255)/255.), b((rgb&255)/255.), a(a) {}
	Color(double r,double g,double b,double a): r(r),g(g),b(b),a(a) {}
	Color alpha(double opacity) const { return {r,g,b,sat(opacity)}; }
	Color light(double s) const { return {sat(r*s),sat(g*s),sat(b*s),a}; }
};
inline Color mix(Color a, Color b, double t) {
	t = sat(t);
	return {a.r+(b.r-a.r)*t,a.g+(b.g-a.g)*t,a.b+(b.b-a.b)*t,a.a+(b.a-a.a)*t};
}

// Identical seeds at every resolution, even for details outside the camera.
inline uint32_t hash(uint32_t x) {
	x ^= x>>16; x *= 0x7feb352d; x ^= x>>15; x *= 0x846ca68b; return x^(x>>16);
}
struct Random {
	uint32_t seed;
	double operator()(double low = 0, double high = 1) {
		return low + (high-low)*(hash(++seed)/4294967296.);
	}
};
inline double noise(double x, double y) {
	int i = int(floor(x)), j = int(floor(y));
	double u = smooth(x-i), v = smooth(y-j);
	auto row = [=](int k) {
		uint32_t cell = uint32_t(i)+k*97777u;
		return hash(cell)*(1-u)+hash(cell+1)*u;
	};
	return (row(j)*(1-v)+row(j+1)*v)/2147483648.-1;
}
inline double fbm(double x,double y,int octaves = 5) {
	double sum = 0, a = .55;
	for (int k=0;k<octaves;k++) {
		sum += a*noise(x,y);
		double next = 1.75*x+1.11*y;
		y = 1.75*y-1.11*x+83; x = next; a *= .51;
	}
	return sum;
}

struct Path {
	CGMutablePathRef p = CGPathCreateMutable();
	Path() = default;
	Path(Point start) { move(start); }
	Path(std::initializer_list<Point> pts) {
		bool first = true;
		for (Point pt:pts) { if (first) move(pt); else line(pt); first = false; }
	}
	Path(const Path& other): p(CGPathCreateMutableCopy(other.p)) {}
	Path& operator=(const Path&) = delete;
	~Path() { CGPathRelease(p); }
	Path& move(Point a) { CGPathMoveToPoint(p,nullptr,a.x,a.y); return *this; }
	Path& line(Point a) { CGPathAddLineToPoint(p,nullptr,a.x,a.y); return *this; }
	Path& q(Point a,Point b) { CGPathAddQuadCurveToPoint(p,nullptr,a.x,a.y,b.x,b.y); return *this; }
	Path& c(Point a,Point b,Point d) { CGPathAddCurveToPoint(p,nullptr,a.x,a.y,b.x,b.y,d.x,d.y); return *this; }
	Path& close() { CGPathCloseSubpath(p); return *this; }
};
inline Path oval(Point c,double rx,double ry) {
	Path p;
	CGPathAddEllipseInRect(p.p,nullptr,CGRectMake(c.x-rx,c.y-ry,rx*2,ry*2)); return p;
}
inline Path box(double x,double y,double w,double h,double r=0) {
	Path p;
	CGPathAddRoundedRect(p.p,nullptr,CGRectMake(x,y,w,h),r,r); return p;
}
inline Path arc(Point c,double r,double start,double end) {
	Path p;
	CGPathAddArc(p.p,nullptr,c.x,c.y,r,start,end,start>end); return p;
}

struct Pixel { uint8_t r,g,b,a; };

struct Canvas {
	int width,height;
	double half;
	std::vector<Pixel> pixels;
	CGColorSpaceRef rgb = CGColorSpaceCreateDeviceRGB();
	CGContextRef ctx;
	Canvas(int w,int h): width(w), height(h), half(w*500./h), pixels(w*h) {
		ctx = CGBitmapContextCreate(pixels.data(),w,h,8,4*w,rgb,
			kCGBitmapByteOrder32Big | uint32_t(kCGImageAlphaPremultipliedLast));
		if (!ctx) std::abort();
		CGContextTranslateCTM(ctx,w*.5,h);
		CGContextScaleCTM(ctx,h*.001,-h*.001);
		CGContextSetLineCap(ctx,kCGLineCapRound);
		CGContextSetLineJoin(ctx,kCGLineJoinRound);
	}
	~Canvas() { CGContextRelease(ctx); CGColorSpaceRelease(rgb); }
	void save() { CGContextSaveGState(ctx); }
	void restore() { CGContextRestoreGState(ctx); }
	void local(Point p,double angle=0,double sx=1,double sy=1) {
		save(); CGContextTranslateCTM(ctx,p.x,p.y); CGContextRotateCTM(ctx,angle); CGContextScaleCTM(ctx,sx,sy);
	}
	void clip(const Path& path) { save(); CGContextAddPath(ctx,path.p); CGContextClip(ctx); }
	void ink(Color c) { CGContextSetRGBFillColor(ctx,c.r,c.g,c.b,c.a); }
	void fill(const Path& path,Color c) {
		ink(c); CGContextAddPath(ctx,path.p); CGContextFillPath(ctx);
	}
	void stroke(const Path& path,Color c,double w) {
		CGContextSetLineWidth(ctx,w); CGContextSetRGBStrokeColor(ctx,c.r,c.g,c.b,c.a);
		CGContextAddPath(ctx,path.p); CGContextStrokePath(ctx);
	}
	void line(Point a,Point b,Color c,double w) { stroke({a,b},c,w); }
	void rect(double x,double y,double w,double h,Color c) {
		ink(c); CGContextFillRect(ctx,CGRectMake(x,y,w,h));
	}
	void dot(Point p,double r,Color c,double aspect = 1) {
		ink(c); CGContextFillEllipseInRect(ctx,CGRectMake(p.x-r,p.y-r*aspect,r*2,r*2*aspect));
	}
	CGGradientRef gradient(std::initializer_list<Color> stops) {
		std::vector<CGFloat> values;
		for (auto s:stops) values.insert(values.end(),{s.r,s.g,s.b,s.a});
		return CGGradientCreateWithColorComponents(rgb,values.data(),nullptr,stops.size());
	}
	void ramp(Point a,Point b,std::initializer_list<Color> stops) {
		auto g = gradient(stops);
		CGContextDrawLinearGradient(ctx,g,a,b,kCGGradientDrawsBeforeStartLocation|kCGGradientDrawsAfterEndLocation);
		CGGradientRelease(g);
	}
	void shade(const Path& p,Point a,Point b,std::initializer_list<Color> stops) {
		clip(p); ramp(a,b,stops); restore();
	}
	void sky(std::initializer_list<Color> stops) { ramp({0,0},{0,1000},stops); }
	void glow(Point p,double r,Color c,double aspect=1) {
		local(p,0,1,aspect);
		auto g = gradient({c,c.alpha(c.a*.57),c.alpha(c.a*.23),c.alpha(c.a*.05),c.alpha(0)});
		CGContextDrawRadialGradient(ctx,g,CGPointZero,0,CGPointZero,r,0);
		CGGradientRelease(g); restore();
	}
	// Parallel, direct sampling for relief, atmospheric scattering and paper tooth.
	// Operates on the complete bitmap in world space, outside Quartz transforms.
	template<class Sample> void filter(Sample f) {
		CGContextFlush(ctx);
		double unit = 1000./height;
		dispatch_apply(height,dispatch_get_global_queue(QOS_CLASS_USER_INITIATED,0),^(size_t j) {
			for (int i=0;i<width;i++) {
				Pixel& p = pixels[j*width+i];
				Color c = f((i+.5)*unit-half,(j+.5)*unit,Color(p.r/255.,p.g/255.,p.b/255.,1));
				p = {uint8_t(sat(c.r)*255+.5),uint8_t(sat(c.g)*255+.5),uint8_t(sat(c.b)*255+.5),255};
			}
		});
	}
	void patina(double strength=1) {
		filter([=](double x,double y,Color c) {
			double grain = noise(x*1.6,y*1.6)*.022 + fbm(x*.052,y*.052,4)*.06;
			double shade = .065*(sq(x/half)+sq((y-470)/530.));
			return c.light(1+strength*grain-shade);
		});
	}
};

using Paint = void (*)(Canvas&);
using Animate = void (*)(Canvas&, double);
struct Illustration { const char* id; Paint paint; Animate animate; };
} // namespace art
