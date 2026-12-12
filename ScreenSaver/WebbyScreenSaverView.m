#import "WebbyRecovery.h"
#import <ScreenSaver/ScreenSaver.h>
#import <WebKit/WebKit.h>
#import <os/log.h>
#import "WebbySaverURL.h"
#import "WebbyDisplayIdentifiers.h"
#import "WebbySaverSpan.h"
#import "WebbySaverRevision.h"

static NSString *const WebsiteKey = @"websiteURL";
static NSString *const SpanKey = @"spanDisplays";
static NSString *const DisplayWebsitesKey = @"displayWebsites";
static NSString *const RevisionKey = @"settingsRevision";

// Webby.app and the saver run in separate sandboxes, so they exchange screen saver settings as a JSON string in a
// distributed notification. The newest revision wins on both sides. Keep these names in step with ScreenSaverSync.swift.
static NSString *const SettingsNotification = @"ca.iwr4th.Webby.ScreenSaver.settings";
static NSString *const RequestNotification = @"ca.iwr4th.Webby.ScreenSaver.request";

static NSString *ScreenUUID(NSScreen *screen) {
	NSNumber *number = screen.deviceDescription[@"NSScreenNumber"];
	if (!number) {
		return nil;
	}

	CFUUIDRef uuid = CGDisplayCreateUUIDFromDisplayID(number.unsignedIntValue);
	if (!uuid) {
		return nil;
	}

	NSString *name = CFBridgingRelease(CFUUIDCreateString(kCFAllocatorDefault, uuid));
	CFRelease(uuid);
	return name;
}

static os_log_t SaverLog(void) {
	static os_log_t log;
	static dispatch_once_t onceToken;
	dispatch_once(&onceToken, ^{
		log = os_log_create("ca.iwr4th.Webby.ScreenSaver", "Rendering");
	});
	return log;
}

@interface WebbyScreenSaverView : ScreenSaverView <WKNavigationDelegate, WKUIDelegate>
@property(nonatomic, strong) NSTextField *messageLabel;
@property(nonatomic, strong) WKWebView *webView;
@property(nonatomic, strong) NSWindow *configurationWindow;
@property(nonatomic, strong) NSTextField *addressField;
@property(nonatomic, strong) NSButton *spanCheckbox;
@property(nonatomic, strong) NSTextField *displayHelp;
@property(nonatomic, copy) NSArray<NSScreen *> *configurationDisplays;
@property(nonatomic, copy) NSDictionary<NSString *, NSTextField *> *displayFields;
@property(nonatomic) BOOL spanEnabled;
@property(nonatomic, copy) NSSet<NSString *> *selectedDisplayIDs;
@property(nonatomic) double loadedRevision;
// The host can keep isAnimating true after sending willstop.
@property(nonatomic) BOOL dismissed;
@property(nonatomic) NSInteger retryAttempt;
@property(nonatomic) NSInteger httpStatus;
@property(nonatomic, strong) NSTimer *retryTimer;
@property(nonatomic, strong) NSURL *requestedWebsite;
@end

@implementation WebbyScreenSaverView

- (instancetype)initWithFrame:(NSRect)frame isPreview:(BOOL)isPreview {
	self = [super initWithFrame:frame isPreview:isPreview];
	if (!self) {
		return nil;
	}

	self.animationTimeInterval = 1;
	self.wantsLayer = YES;
	self.layer.backgroundColor = NSColor.blackColor.CGColor;
	self.layer.masksToBounds = YES;
	self.messageLabel = [NSTextField wrappingLabelWithString:@""];
	self.messageLabel.textColor = NSColor.whiteColor;
	self.messageLabel.alignment = NSTextAlignmentCenter;
	self.messageLabel.translatesAutoresizingMaskIntoConstraints = NO;
	[self addSubview:self.messageLabel];
	[NSLayoutConstraint activateConstraints:@[
		[self.messageLabel.centerXAnchor constraintEqualToAnchor:self.centerXAnchor],
		[self.messageLabel.centerYAnchor constraintEqualToAnchor:self.centerYAnchor],
		[self.messageLabel.widthAnchor constraintLessThanOrEqualToAnchor:self.widthAnchor multiplier:0.8]
	]];
	[self showMessage:@"Webby Screen Saver"];

	NSDistributedNotificationCenter *center = NSDistributedNotificationCenter.defaultCenter;
	[center addObserver:self selector:@selector(receiveSettings:) name:SettingsNotification object:nil
		suspensionBehavior:NSNotificationSuspensionBehaviorDeliverImmediately];
	if (!isPreview) {
		// On macOS 14 and later the legacy screen saver host may keep a saver alive without calling stopAnimation
		// after it is dismissed, so stop the page as soon as macOS says the screen saver is ending.
		[center addObserver:self selector:@selector(screenSaverWillStop:) name:@"com.apple.screensaver.willstop" object:nil];
		[center addObserver:self selector:@selector(screenSaverDidStart:) name:@"com.apple.screensaver.didstart" object:nil];
	}
	[self requestSettings];
	return self;
}

- (void)dealloc {
	[NSDistributedNotificationCenter.defaultCenter removeObserver:self];
}

- (void)screenSaverWillStop:(NSNotification *)notification {
	os_log(SaverLog(), "Screen saver will stop");
	self.dismissed = YES;
	[self removeWebsite];
}

- (void)screenSaverDidStart:(NSNotification *)notification {
	self.dismissed = NO;
	if (self.window && !self.webView) {
		[self loadWebsite];
	}
}

- (NSDictionary *)settingsDictionary {
	ScreenSaverDefaults *preferences = self.preferences;
	[preferences synchronize];
	double revision = [preferences doubleForKey:RevisionKey];
	if (revision <= 0) {
		return nil;
	}

	return @{
		@"revision": @(revision),
		@"website": [preferences stringForKey:WebsiteKey] ?: @"",
		@"span": @([preferences boolForKey:SpanKey]),
		@"displayWebsites": [preferences dictionaryForKey:DisplayWebsitesKey] ?: @{}
	};
}

- (NSString *)settingsJSON {
	NSDictionary *settings = [self settingsDictionary];
	if (!settings) {
		return nil;
	}
	NSData *data = [NSJSONSerialization dataWithJSONObject:settings options:0 error:nil];
	return data ? [[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding] : nil;
}

/// Ask Webby for newer settings, sending ours so Webby can pick up changes made in Options.
- (void)requestSettings {
	[NSDistributedNotificationCenter.defaultCenter postNotificationName:RequestNotification object:[self settingsJSON]
		userInfo:nil deliverImmediately:YES];
}

- (void)publishSettings {
	NSString *json = [self settingsJSON];
	if (json) {
		[NSDistributedNotificationCenter.defaultCenter postNotificationName:SettingsNotification object:json
			userInfo:nil deliverImmediately:YES];
	}
}

- (void)receiveSettings:(NSNotification *)notification {
	if (![notification.object isKindOfClass:NSString.class]) {
		return;
	}

	NSData *data = [(NSString *)notification.object dataUsingEncoding:NSUTF8StringEncoding];
	NSDictionary *settings = data ? [NSJSONSerialization JSONObjectWithData:data options:0 error:nil] : nil;
	if (![settings isKindOfClass:NSDictionary.class] || ![settings[@"revision"] isKindOfClass:NSNumber.class]) {
		return;
	}

	double revision = [settings[@"revision"] doubleValue];
	ScreenSaverDefaults *preferences = self.preferences;
	[preferences synchronize];
	if (revision > [preferences doubleForKey:RevisionKey]) {
		NSString *website = [settings[@"website"] isKindOfClass:NSString.class] ? settings[@"website"] : @"";
		NSURL *websiteURL = WebbySaverURL(website);
		NSMutableDictionary *assigned = [NSMutableDictionary dictionary];
		NSDictionary *displayWebsites = settings[@"displayWebsites"];
		if ([displayWebsites isKindOfClass:NSDictionary.class]) {
			for (id identifier in displayWebsites) {
				id address = displayWebsites[identifier];
				NSURL *url = [identifier isKindOfClass:NSString.class] && [address isKindOfClass:NSString.class] ? WebbySaverURL(address) : nil;
				if (url) {
					assigned[identifier] = url.absoluteString;
				}
			}
		}
		[preferences setObject:websiteURL.absoluteString ?: @"" forKey:WebsiteKey];
		[preferences setBool:[settings[@"span"] boolValue] forKey:SpanKey];
		[preferences setObject:assigned forKey:DisplayWebsitesKey];
		[preferences setDouble:revision forKey:RevisionKey];
		[preferences synchronize];
		os_log(SaverLog(), "Received settings from Webby");
	}

	// Several saver views share one process and one set of preferences, so each view tracks what it loaded.
	if (!self.dismissed && revision > self.loadedRevision && self.window && (self.webView || self.isAnimating)) {
		[self loadWebsite];
	}
}

- (ScreenSaverDefaults *)preferences {
	return [ScreenSaverDefaults defaultsForModuleWithName:@"ca.iwr4th.Webby.ScreenSaver"];
}

- (NSURL *)configuredWebsite {
	ScreenSaverDefaults *preferences = self.preferences;
	[preferences synchronize];
	NSString *builtInAddress = [[NSBundle bundleForClass:WebbyScreenSaverView.class] objectForInfoDictionaryKey:@"WebbyDefaultWebsiteURL"];
	return WebbySaverEffectiveURL([preferences stringForKey:WebsiteKey], builtInAddress);
}

- (BOOL)configuredSpan {
	ScreenSaverDefaults *preferences = self.preferences;
	[preferences synchronize];
	NSNumber *saved = [preferences objectForKey:SpanKey];
	NSString *builtIn = [[NSBundle bundleForClass:WebbyScreenSaverView.class] objectForInfoDictionaryKey:@"WebbyDefaultSaverSpan"];
	return saved ? saved.boolValue : builtIn.boolValue;
}

- (NSSet<NSString *> *)configuredDisplayIDs {
	NSString *configured = [[NSBundle bundleForClass:WebbyScreenSaverView.class] objectForInfoDictionaryKey:@"WebbyDefaultSaverDisplayIDs"];
	NSMutableSet<NSString *> *identifiers = [NSMutableSet set];
	for (NSString *value in [configured componentsSeparatedByString:@","]) {
		NSUUID *identifier = [[NSUUID alloc] initWithUUIDString:[value stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceCharacterSet]];
		if (identifier) {
			[identifiers addObject:identifier.UUIDString];
		}
	}
	return identifiers;
}

- (NSRect)websiteFrame {
	if (self.isPreview || !self.spanEnabled) {
		return self.bounds;
	}

	NSScreen *current = self.window.screen;
	if (!current || !NSEqualSizes(current.frame.size, self.bounds.size)) {
		return self.bounds;
	}

	NSMutableArray<NSValue *> *frames = [NSMutableArray array];
	for (NSScreen *screen in NSScreen.screens) {
		NSString *identifier = ScreenUUID(screen);
		if (self.selectedDisplayIDs.count == 0 || (identifier && [self.selectedDisplayIDs containsObject:identifier])) {
			[frames addObject:[NSValue valueWithRect:screen.frame]];
		}
	}
	NSRect span = WebbySaverSpanFrame(current.frame, frames);
	return NSIsEmptyRect(span) ? self.bounds : span;
}

- (void)layout {
	[super layout];
	if (self.webView) {
		NSRect frame = [self websiteFrame];
		if (!NSEqualRects(self.webView.frame, frame)) {
			self.webView.frame = frame;
		}
	}
}

- (void)startAnimation {
	self.dismissed = NO;
	[super startAnimation];
	if (!self.webView) {
		[self loadWebsite];
	}
}

- (void)stopAnimation {
	self.dismissed = YES;
	[self removeWebsite];
	[super stopAnimation];
}

- (void)viewDidMoveToWindow {
	[super viewDidMoveToWindow];
	if (!self.window) {
		[self removeWebsite];
	}
}

- (void)removeWebsite {
	[self.retryTimer invalidate];
	self.retryTimer = nil;
	self.retryAttempt = 0;
	self.requestedWebsite = nil;
	self.webView.navigationDelegate = nil;
	self.webView.UIDelegate = nil;
	[self.webView stopLoading];
	[self.webView removeFromSuperview];
	self.webView = nil;
}

- (void)showMessage:(NSString *)message {
	self.messageLabel.stringValue = message;
	self.messageLabel.hidden = NO;
}

- (void)loadWebsite {
	[self removeWebsite];
	self.loadedRevision = [self.preferences doubleForKey:RevisionKey];
	self.spanEnabled = [self configuredSpan];
	self.selectedDisplayIDs = [self configuredDisplayIDs];
	NSURL *website = WebbySaverDisplayURL([self configuredWebsite], [self.preferences dictionaryForKey:DisplayWebsitesKey],
		ScreenUUID(self.window.screen), self.spanEnabled || self.isPreview);
	if (!website) {
		os_log(SaverLog(), "No configured website (preview=%{public}d)", self.isPreview);
		[self showMessage:@"Choose a website in Webby Settings → Screen Saver, or in Options."];
		return;
	}

	[self showMessage:@"Loading website…"];
	WKWebViewConfiguration *configuration = [WKWebViewConfiguration new];
	configuration.websiteDataStore = WKWebsiteDataStore.nonPersistentDataStore;
	configuration.preferences.javaScriptCanOpenWindowsAutomatically = NO;
	configuration.allowsAirPlayForMediaPlayback = NO;
	configuration.mediaTypesRequiringUserActionForPlayback = WKAudiovisualMediaTypeAudio;
	NSString *muteMedia =
		@"const mute = event => { if (event.target instanceof HTMLMediaElement && !event.target.muted) event.target.muted = true; };"
		"for (const event of ['play', 'volumechange']) document.addEventListener(event, mute, true);"
		"new MutationObserver(records => {"
		"  for (const record of records) for (const node of record.addedNodes) {"
		"    if (node instanceof HTMLMediaElement) node.muted = true;"
		"    for (const media of node.querySelectorAll?.('audio,video') || []) media.muted = true;"
		"  }"
		"}).observe(document, { childList: true, subtree: true });";
	[configuration.userContentController addUserScript:[[WKUserScript alloc]
		initWithSource:muteMedia
		injectionTime:WKUserScriptInjectionTimeAtDocumentStart
		forMainFrameOnly:NO
		inContentWorld:WKContentWorld.defaultClientWorld]];

	WKWebView *webView = [[WKWebView alloc] initWithFrame:[self websiteFrame] configuration:configuration];
	webView.navigationDelegate = self;
	webView.UIDelegate = self;
	webView.hidden = YES;
	[self addSubview:webView positioned:NSWindowBelow relativeTo:self.messageLabel];
	self.webView = webView;
	self.requestedWebsite = website;
	[webView loadRequest:[NSURLRequest requestWithURL:website]];
}

- (void)webView:(WKWebView *)webView decidePolicyForNavigationAction:(WKNavigationAction *)action
	decisionHandler:(void (^)(WKNavigationActionPolicy))decisionHandler {
	BOOL allowed = !action.shouldPerformDownload && action.targetFrame
		&& (!action.targetFrame.isMainFrame || WebbySaverURL(action.request.URL.absoluteString));
	decisionHandler(allowed ? WKNavigationActionPolicyAllow : WKNavigationActionPolicyCancel);
}

- (void)webView:(WKWebView *)webView decidePolicyForNavigationResponse:(WKNavigationResponse *)response
	decisionHandler:(void (^)(WKNavigationResponsePolicy))decisionHandler {
	if (webView == self.webView && response.isForMainFrame && [response.response isKindOfClass:NSHTTPURLResponse.class]) {
		self.httpStatus = ((NSHTTPURLResponse *)response.response).statusCode;
	}
	decisionHandler(response.canShowMIMEType ? WKNavigationResponsePolicyAllow : WKNavigationResponsePolicyCancel);
}

- (void)webView:(WKWebView *)webView didStartProvisionalNavigation:(WKNavigation *)navigation {
	if (webView != self.webView) return;
	[self.retryTimer invalidate];
	self.retryTimer = nil;
	self.httpStatus = 0;
}

- (void)webView:(WKWebView *)webView didFinishNavigation:(WKNavigation *)navigation {
	if (webView == self.webView) {
		if (WebbyCanRetry(nil, self.httpStatus)) {
			[self handleFailure:webView error:nil];
			return;
		}
		self.retryAttempt = 0;
		self.messageLabel.hidden = YES;
		webView.hidden = NO;
		NSRect frame = webView.frame;
		NSRect windowFrame = self.window.frame;
		NSNumber *display = self.window.screen.deviceDescription[@"NSScreenNumber"];
		[webView evaluateJavaScript:@"[window.innerWidth, window.innerHeight]" completionHandler:^(id result, NSError *error) {
			if ([result isKindOfClass:NSArray.class] && [result count] == 2) {
				os_log(SaverLog(), "Browser ready (preview=%{public}d, display=%{public}u, viewport=%{public}dx%{public}d, clip=%{public}.0f,%{public}.0f, host=%{public}.0f,%{public}.0f)",
					self.isPreview, display.unsignedIntValue, [result[0] intValue], [result[1] intValue],
					-NSMinX(frame), -NSMinY(frame), NSMinX(windowFrame), NSMinY(windowFrame));
			}
		}];
	}
}

- (void)handleFailure:(WKWebView *)webView error:(NSError *)error {
	if (webView != self.webView || self.dismissed || self.retryTimer) return;
	if ([error.domain isEqualToString:NSURLErrorDomain] && error.code == NSURLErrorCancelled) return;
	webView.hidden = YES;
	[self showMessage:@"Webby couldn’t load the screen saver website."];
	if (!WebbyCanRetry(error, self.httpStatus)) return;

	__weak WebbyScreenSaverView *weakSelf = self;
	self.retryTimer = [NSTimer scheduledTimerWithTimeInterval:WebbyRetrySeconds(self.retryAttempt++) repeats:NO block:^(NSTimer *timer) {
		WebbyScreenSaverView *view = weakSelf;
		if (view.retryTimer != timer || view.dismissed || !view.requestedWebsite) return;
		view.retryTimer = nil;
		[view.webView loadRequest:[NSURLRequest requestWithURL:view.requestedWebsite]];
	}];
}

- (void)webView:(WKWebView *)webView didFailNavigation:(WKNavigation *)navigation withError:(NSError *)error {
	[self handleFailure:webView error:error];
}

- (void)webView:(WKWebView *)webView didFailProvisionalNavigation:(WKNavigation *)navigation withError:(NSError *)error {
	[self handleFailure:webView error:error];
}

- (void)webViewWebContentProcessDidTerminate:(WKWebView *)webView {
	[self handleFailure:webView error:nil];
}

- (void)webView:(WKWebView *)webView requestMediaCapturePermissionForOrigin:(WKSecurityOrigin *)origin
	initiatedByFrame:(WKFrameInfo *)frame type:(WKMediaCaptureType)type
	decisionHandler:(void (^)(WKPermissionDecision))decisionHandler {
	decisionHandler(WKPermissionDecisionDeny);
}

- (BOOL)hasConfigureSheet {
	return YES;
}

- (NSWindow *)configureSheet {
	if (!self.configurationWindow) {
		NSArray<NSScreen *> *screens = NSScreen.screens;
		self.configurationDisplays = screens;
		CGFloat height = 212 + 34 * screens.count;
		NSRect frame = NSMakeRect(0, 0, 500, height);
		NSWindow *window = [[NSWindow alloc] initWithContentRect:frame
			styleMask:NSWindowStyleMaskTitled backing:NSBackingStoreBuffered defer:NO];
		window.title = @"Webby Screen Saver";
		window.releasedWhenClosed = NO;

		NSTextField *label = [NSTextField labelWithString:@"Default website"];
		label.frame = NSMakeRect(20, height - 36, 460, 20);
		[window.contentView addSubview:label];

		self.addressField = [[NSTextField alloc] initWithFrame:NSMakeRect(20, height - 68, 460, 24)];
		self.addressField.placeholderString = @"https://example.org";
		[self.addressField setAccessibilityLabel:@"Website address"];
		[window.contentView addSubview:self.addressField];

		self.spanCheckbox = [NSButton checkboxWithTitle:@"Span one website across all displays" target:self action:@selector(updateDisplayFields)];
		self.spanCheckbox.frame = NSMakeRect(20, height - 97, 460, 20);
		[window.contentView addSubview:self.spanCheckbox];

		NSTextField *displayTitle = [NSTextField labelWithString:@"Websites by display"];
		displayTitle.font = [NSFont boldSystemFontOfSize:NSFont.systemFontSize];
		displayTitle.frame = NSMakeRect(20, height - 131, 460, 20);
		[window.contentView addSubview:displayTitle];

		NSMutableDictionary<NSString *, NSTextField *> *fields = [NSMutableDictionary dictionary];
		for (NSUInteger index = 0; index < screens.count; index++) {
			NSScreen *screen = screens[index];
			NSString *identifier = ScreenUUID(screen);
			if (!identifier) {
				continue;
			}

			CGFloat y = height - 162 - 34 * index;
			NSString *title = [NSString stringWithFormat:@"%@ · %lu", screen.localizedName, (unsigned long)(index + 1)];
			NSTextField *name = [NSTextField labelWithString:title];
			name.frame = NSMakeRect(20, y, 179, 23);
			name.lineBreakMode = NSLineBreakByTruncatingTail;
			[window.contentView addSubview:name];

			NSTextField *address = [[NSTextField alloc] initWithFrame:NSMakeRect(200, y, 280, 24)];
			address.placeholderString = @"Use default website";
			[address setAccessibilityLabel:[title stringByAppendingString:@" website"]];
			[window.contentView addSubview:address];
			fields[identifier] = address;
		}
		self.displayFields = fields;

		self.displayHelp = [NSTextField labelWithString:@""];
		self.displayHelp.textColor = NSColor.secondaryLabelColor;
		self.displayHelp.frame = NSMakeRect(20, 47, 460, 20);
		[window.contentView addSubview:self.displayHelp];

		NSButton *identify = [NSButton buttonWithTitle:@"Identify Displays" target:self action:@selector(identifyDisplays:)];
		identify.frame = NSMakeRect(20, 12, 145, 32);
		identify.enabled = screens.count > 0;
		identify.toolTip = @"Show each display’s number on its screen for three seconds.";
		[window.contentView addSubview:identify];

		NSButton *cancel = [NSButton buttonWithTitle:@"Cancel" target:self action:@selector(cancelConfiguration:)];
		cancel.frame = NSMakeRect(304, 12, 82, 32);
		cancel.keyEquivalent = @"\e";
		[window.contentView addSubview:cancel];

		NSButton *save = [NSButton buttonWithTitle:@"Save" target:self action:@selector(saveConfiguration:)];
		save.frame = NSMakeRect(398, 12, 82, 32);
		save.keyEquivalent = @"\r";
		[window.contentView addSubview:save];

		window.initialFirstResponder = self.addressField;
		self.configurationWindow = window;
	}

	self.addressField.stringValue = [self configuredWebsite].absoluteString ?: @"";
	self.spanCheckbox.state = [self configuredSpan] ? NSControlStateValueOn : NSControlStateValueOff;
	NSDictionary *saved = [self.preferences dictionaryForKey:DisplayWebsitesKey];
	for (NSString *identifier in self.displayFields) {
		self.displayFields[identifier].stringValue = WebbySaverURL(saved[identifier]).absoluteString ?: @"";
	}
	[self updateDisplayFields];
	return self.configurationWindow;
}

- (void)updateDisplayFields {
	BOOL span = self.spanCheckbox.state == NSControlStateValueOn;
	for (NSTextField *field in self.displayFields.allValues) {
		field.enabled = !span;
	}
	self.displayHelp.stringValue = span
		? @"Span uses the default website. Separate websites are kept for later."
		: @"Leave any display blank to use the default website there.";
}

- (void)identifyDisplays:(id)sender {
	WebbyIdentifyDisplays(self.configurationDisplays);
}

- (void)cancelConfiguration:(id)sender {
	[self closeConfigurationWithResponse:NSModalResponseCancel];
}

- (void)saveConfiguration:(id)sender {
	NSString *value = [self.addressField.stringValue stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
	NSURL *website = WebbySaverURL(value);
	if (WebbyMissingSpanAddress(self.spanCheckbox.state == NSControlStateValueOn, value) || (value.length && !website)) {
		[self showInvalidAddress];
		return;
	}

	ScreenSaverDefaults *preferences = self.preferences;
	NSMutableDictionary *assigned = [[preferences dictionaryForKey:DisplayWebsitesKey] mutableCopy] ?: [NSMutableDictionary dictionary];
	BOOL span = self.spanCheckbox.state == NSControlStateValueOn;
	if (!span) {
		for (NSString *identifier in self.displayFields) {
			NSString *address = [self.displayFields[identifier].stringValue stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
			NSURL *url = WebbySaverURL(address);
			if (address.length && !url) {
				[self showInvalidAddress];
				return;
			}
			assigned[identifier] = url.absoluteString;
		}
	}
	[preferences setObject:assigned forKey:DisplayWebsitesKey];
	[preferences setObject:website.absoluteString ?: @"" forKey:WebsiteKey];
	[preferences setBool:span forKey:SpanKey];
	double revision = WebbyNextRevision([preferences doubleForKey:RevisionKey], NSDate.date.timeIntervalSince1970);
	[preferences setDouble:revision forKey:RevisionKey];
	if (!preferences || ![preferences synchronize]) {
		NSAlert *alert = [NSAlert new];
		alert.messageText = @"Webby couldn’t save the website address.";
		alert.informativeText = @"Close System Settings, reopen Screen Saver Options, and try again.";
		[alert beginSheetModalForWindow:self.configurationWindow completionHandler:nil];
		return;
	}
	[self closeConfigurationWithResponse:NSModalResponseOK];
	[self publishSettings];

	if (!self.dismissed && (self.isAnimating || self.isPreview)) {
		[self loadWebsite];
	}
}

- (void)showInvalidAddress {
	NSAlert *alert = [NSAlert new];
	alert.messageText = @"Enter a valid website address";
	alert.informativeText = @"Use a complete http:// or https:// address without a username or password.";
	[alert beginSheetModalForWindow:self.configurationWindow completionHandler:nil];
}

- (void)closeConfigurationWithResponse:(NSModalResponse)response {
	NSWindow *window = self.configurationWindow;
	if (window.sheetParent) {
		[window.sheetParent endSheet:window returnCode:response];
	} else {
		[window orderOut:self];
	}
}
@end
