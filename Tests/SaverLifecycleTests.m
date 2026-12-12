#import "../ScreenSaver/WebbyScreenSaverView.m"
#import <assert.h>

// Exercise the real callbacks off screen without touching saved settings or loading a site.
@interface TestSaver : WebbyScreenSaverView
@property NSInteger loads;
@end

@implementation TestSaver
- (void)requestSettings {}
- (ScreenSaverDefaults *)preferences { return nil; }
- (void)loadWebsite { self.loads++; }
@end

int main(void) {
	@autoreleasepool {
		[NSApplication sharedApplication];
		NSRect frame = NSMakeRect(0, 0, 320, 200);
		NSWindow *window = [[NSWindow alloc] initWithContentRect:frame styleMask:NSWindowStyleMaskBorderless
			backing:NSBackingStoreBuffered defer:YES];
		TestSaver *view = [[TestSaver alloc] initWithFrame:frame isPreview:NO];
		[NSDistributedNotificationCenter.defaultCenter removeObserver:view];
		window.contentView = view;
		NSNotification *settings = [NSNotification notificationWithName:@"test"
			object:@"{\"revision\":1,\"website\":\"https://example.org/\"}"];
		for (int i = 0; i < 25; i++) {
			NSInteger before = view.loads;
			[view startAnimation];
			assert(view.loads == before + 1);
			[view receiveSettings:settings];
			assert(view.loads == before + 2);
			[view screenSaverWillStop:nil];
			[view receiveSettings:settings];
			assert(view.loads == before + 2);
			[view screenSaverDidStart:nil];
			assert(view.loads == before + 3);
			[view stopAnimation];
			[view receiveSettings:settings];
			assert(view.loads == before + 3);
		}

		// Simulate rapid saves, a backwards clock adjustment, then normal time.
		double now = 1800000000;
		double revision = now;
		for (int i = 0; i < 1000; i++) {
			double next = WebbyNextRevision(revision, now - (i % 2));
			assert(next > revision);
			revision = next;
		}
		assert(revision < now + 1);
		assert(WebbyNextRevision(revision, now + 1) == now + 1);
		puts("Saver lifecycle and revision tests passed.");
	}
}
