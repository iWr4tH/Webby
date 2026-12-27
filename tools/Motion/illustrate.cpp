// macOS offline renderer. Frames are written as tightly packed RGBA to stdout.
#include "Canvas.h"
#include "Daylight.h"
#include "Celestial.h"
#include "AfterDark.h"
#include "Mechanisms.h"
#include "Slipstream.h"
#include "Shallows.h"
#include "Mineral.h"
#include "Bioluminescence.h"
#include "Passages.h"

using namespace art;

const Illustration collection[] = {
	{"Meadow", meadow, breeze},
	{"Cirrus", thermals, balloons},
	{"Grove", rainforest, cascade},
	{"Turtle", nebula, swim},
	{"Selene", moon, transit},
	{"Neon", district, nightTrain},
	{"Rain", street, runnels},
	{"Pulse", studio, equalizer},
	{"Meridian", orrery, escapement},
	{"Vault", gallery, hoists},
	{"Coupe", hangar, jump},
	{"Swell", ocean, spindrift},
	{"Koi", pond, brocade},
	{"Mica", badlands, greeting},
	{"Ochre", dunes, pennants},
	{"Drift", trench, medusae},
	{"Poppy", garden, pollinators},
	{"Tram", summit, gondolas},
	{"Beacon", headland, flash},
	{"Flotilla", paper, origami},
};

int main(int argc,char** argv) {
	if (argc == 2 && !strcmp(argv[1],"--list")) {
		for (const auto& scene:collection) puts(scene.id);
		return 0;
	}
	if (argc != 6) {
		fprintf(stderr,"Usage: illustrate scene width height firstFrame count\n");
		return 1;
	}
	int width = atoi(argv[2]), height = atoi(argv[3]), first = atoi(argv[4]), count = atoi(argv[5]);
	if (width < 1 || width > 7680 || height < 1 || height > 2160 || count < 1 || count > 481
		|| first < 0 || first > 480) return 1;
	for (const auto& scene:collection) {
		if (strcmp(scene.id,argv[1])) continue;
		Canvas canvas(width,height);
		scene.paint(canvas);
		CGContextFlush(canvas.ctx);
		const auto background = canvas.pixels;
		for (int i=first; i<first+count; i++) {
			if (i != first) std::copy(background.begin(),background.end(),canvas.pixels.begin());
			// Do not wrap here. Tests can sample the true endpoint at 2π.
			scene.animate(canvas,tau*i/480.);
			CGContextFlush(canvas.ctx);
			if (fwrite(canvas.pixels.data(),sizeof(Pixel),background.size(),stdout) != background.size()) return 1;
		}
		return fflush(stdout) == 0 ? 0 : 1;
	}
	fprintf(stderr,"Unknown scene %s\n",argv[1]);
	return 1;
}
