#import "WebbySaverSpan.h"

NSRect WebbySaverSpanFrame(NSRect display, NSArray<NSValue *> *selectedDisplays) {
	NSRect canvas = NSZeroRect;
	BOOL includesDisplay = NO;
	for (NSValue *value in selectedDisplays) {
		NSRect frame = value.rectValue;
		if (NSIsEmptyRect(frame)) {
			continue;
		}

		includesDisplay |= NSEqualRects(display, frame);
		canvas = NSUnionRect(canvas, frame);
	}

	return includesDisplay ? NSOffsetRect(canvas, -NSMinX(display), -NSMinY(display)) : NSZeroRect;
}
