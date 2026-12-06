#import "WebbyDisplayIdentifiers.h"

void WebbyIdentifyDisplays(NSArray<NSScreen *> *screens) {
	static NSArray<NSPanel *> *visiblePanels;
	static NSTimer *dismissTimer;
	[dismissTimer invalidate];
	for (NSPanel *panel in visiblePanels) {
		[panel orderOut:nil];
	}

	NSMutableArray<NSPanel *> *panels = [NSMutableArray array];
	[screens enumerateObjectsUsingBlock:^(NSScreen *screen, NSUInteger index, BOOL *stop) {
		NSRect area = screen.visibleFrame;
		NSSize size = NSMakeSize(MIN(172, NSWidth(area)), MIN(122, NSHeight(area)));
		NSRect bounds = NSMakeRect(NSMidX(area) - size.width / 2, NSMidY(area) - size.height / 2,
			size.width, size.height);
		NSPanel *panel = [[NSPanel alloc] initWithContentRect:bounds
			styleMask:NSWindowStyleMaskBorderless | NSWindowStyleMaskNonactivatingPanel
			backing:NSBackingStoreBuffered defer:NO screen:screen];
		// The initializer interprets the rectangle relative to its screen.
		[panel setFrame:bounds display:NO];
		panel.backgroundColor = [NSColor colorWithWhite:0.10 alpha:1];
		panel.hasShadow = YES;
		panel.ignoresMouseEvents = YES;
		panel.level = NSStatusWindowLevel;
		panel.collectionBehavior = NSWindowCollectionBehaviorMoveToActiveSpace | NSWindowCollectionBehaviorTransient
			| NSWindowCollectionBehaviorIgnoresCycle;

		NSTextField *number = [NSTextField labelWithString:[NSString stringWithFormat:@"%lu", (unsigned long)(index + 1)]];
		number.font = [NSFont monospacedDigitSystemFontOfSize:MIN(72, size.height * 0.58) weight:NSFontWeightSemibold];
		number.textColor = NSColor.whiteColor;
		number.alignment = NSTextAlignmentCenter;
		NSSize labelSize = number.intrinsicContentSize;
		number.frame = NSMakeRect(0, (size.height - labelSize.height) / 2, size.width, labelSize.height);
		[panel.contentView addSubview:number];
		[panels addObject:panel];
		[panel orderFrontRegardless];
	}];

	visiblePanels = panels;
	dismissTimer = [NSTimer timerWithTimeInterval:3 repeats:NO block:^(NSTimer *timer) {
		for (NSPanel *panel in visiblePanels) {
			[panel orderOut:nil];
		}
		visiblePanels = nil;
		dismissTimer = nil;
	}];
	[NSRunLoop.mainRunLoop addTimer:dismissTimer forMode:NSRunLoopCommonModes];
}
