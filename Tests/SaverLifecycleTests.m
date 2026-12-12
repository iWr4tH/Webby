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

@interface TestPage : WKWebView
@property NSInteger requests;
@end

@implementation TestPage
- (WKNavigation *)loadRequest:(NSURLRequest *)request {
	assert([request.URL.host isEqualToString:@"example.org"]);
	self.requests++;
	return nil;
}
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

		assert(WebbyMissingSpanAddress(YES, @"  "));
		assert(!WebbyMissingSpanAddress(NO, @""));
		assert(!WebbyMissingSpanAddress(YES, @"https://example.org/"));
		assert(WebbyCanRetry(nil, 502) && WebbyCanRetry(nil, 503) && WebbyCanRetry(nil, 504));
		assert(!WebbyCanRetry(nil, 401) && !WebbyCanRetry(nil, 404));
		assert(!WebbyCanRetry([NSError errorWithDomain:NSURLErrorDomain code:NSURLErrorServerCertificateUntrusted userInfo:nil], 0));
		assert(WebbyRetrySeconds(0) == 10 && WebbyRetrySeconds(1) == 30 && WebbyRetrySeconds(30) == 60);

		[view startAnimation];
		TestPage *page = [[TestPage alloc] initWithFrame:frame configuration:[WKWebViewConfiguration new]];
		view.webView = page;
		view.requestedWebsite = [NSURL URLWithString:@"https://example.org/"];
		NSError *offline = [NSError errorWithDomain:NSURLErrorDomain code:NSURLErrorNotConnectedToInternet userInfo:nil];
		[view webView:page didFailProvisionalNavigation:nil withError:offline];
		NSTimer *first = view.retryTimer;
		assert(first.valid && view.retryAttempt == 1);
		[view webView:page didFailNavigation:nil withError:offline];
		assert(view.retryTimer == first);
		[first fire];
		assert(page.requests == 1 && !view.retryTimer);
		[view webView:page didFailNavigation:nil withError:offline];
		NSTimer *second = view.retryTimer;
		assert(second.valid && view.retryAttempt == 2);
		[view screenSaverWillStop:nil];
		[second fire];
		assert(!second.valid && !view.retryTimer && page.requests == 1);
		[view stopAnimation];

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
