#import <ScreenSaver/ScreenSaver.h>
#import <WebKit/WebKit.h>
#import <os/log.h>
#import "WebbySaverURL.h"
#import "WebbyDisplayIdentifiers.h"
#import "WebbySaverSpan.h"

static NSString *const WebsiteKey = @"websiteURL";
static NSString *const SpanKey = @"spanDisplays";
static NSString *const DisplayWebsitesKey = @"displayWebsites";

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
	return self;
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
	[super startAnimation];
	[self loadWebsite];
}

- (void)stopAnimation {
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
	self.spanEnabled = [self configuredSpan];
	self.selectedDisplayIDs = [self configuredDisplayIDs];
	NSURL *website = WebbySaverDisplayURL([self configuredWebsite], [self.preferences dictionaryForKey:DisplayWebsitesKey],
		ScreenUUID(self.window.screen), self.spanEnabled || self.isPreview);
	if (!website) {
		os_log(SaverLog(), "No configured website (preview=%{public}d)", self.isPreview);
		[self showMessage:@"Choose a website in Webby’s Screen Saver Options."];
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
	decisionHandler(response.canShowMIMEType ? WKNavigationResponsePolicyAllow : WKNavigationResponsePolicyCancel);
}

- (void)webView:(WKWebView *)webView didFinishNavigation:(WKNavigation *)navigation {
	if (webView == self.webView) {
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

- (void)showLoadErrorForWebView:(WKWebView *)webView {
	if (webView == self.webView) {
		webView.hidden = YES;
		[self showMessage:@"Webby couldn’t load the screen saver website."];
	}
}

- (void)webView:(WKWebView *)webView didFailNavigation:(WKNavigation *)navigation withError:(NSError *)error {
	[self showLoadErrorForWebView:webView];
}

- (void)webView:(WKWebView *)webView didFailProvisionalNavigation:(WKNavigation *)navigation withError:(NSError *)error {
	[self showLoadErrorForWebView:webView];
}

- (void)webViewWebContentProcessDidTerminate:(WKWebView *)webView {
	[self showLoadErrorForWebView:webView];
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

		self.spanCheckbox = [NSButton checkboxWithTitle:@"Span across displays" target:self action:@selector(updateDisplayFields)];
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
	if (value.length && !website) {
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
	if (!preferences || ![preferences synchronize]) {
		NSAlert *alert = [NSAlert new];
		alert.messageText = @"Webby couldn’t save the website address.";
		alert.informativeText = @"Close System Settings, reopen Screen Saver Options, and try again.";
		[alert beginSheetModalForWindow:self.configurationWindow completionHandler:nil];
		return;
	}
	[self closeConfigurationWithResponse:NSModalResponseOK];

	if (self.isAnimating || self.isPreview) {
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
