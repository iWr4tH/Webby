#import "../ScreenSaver/WebbySaverSpan.h"
#import <assert.h>
#import <stdio.h>

int main(void) {
	@autoreleasepool {
		NSRect left = NSMakeRect(-1920, 116, 1920, 1080);
		NSRect center = NSMakeRect(0, 0, 2560, 1440);
		NSRect right = NSMakeRect(2560, 116, 1920, 1080);
		NSRect excluded = NSMakeRect(-1135, -673, 1135, 789);
		NSArray<NSValue *> *screens = @[[NSValue valueWithRect:right], [NSValue valueWithRect:left], [NSValue valueWithRect:center]];

		assert(NSEqualRects(WebbySaverSpanFrame(left, screens), NSMakeRect(0, -116, 6400, 1440)));
		assert(NSEqualRects(WebbySaverSpanFrame(center, screens), NSMakeRect(-1920, 0, 6400, 1440)));
		assert(NSEqualRects(WebbySaverSpanFrame(right, screens), NSMakeRect(-4480, -116, 6400, 1440)));
		assert(NSIsEmptyRect(WebbySaverSpanFrame(excluded, screens)));
		assert(NSIsEmptyRect(WebbySaverSpanFrame(center, @[])));
		assert(NSEqualRects(WebbySaverSpanFrame(center, @[[NSValue valueWithRect:center]]), NSMakeRect(0, 0, 2560, 1440)));

		NSRect upper = NSMakeRect(80, 1640, 1440, 2560);
		NSArray<NSValue *> *stacked = @[[NSValue valueWithRect:center], [NSValue valueWithRect:upper]];
		assert(NSEqualRects(WebbySaverSpanFrame(upper, stacked), NSMakeRect(-80, -1640, 2560, 4200)));
		puts("Screen saver span geometry tests passed.");
	}
}
