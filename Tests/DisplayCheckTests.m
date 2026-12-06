#import <AppKit/AppKit.h>
#import <WebKit/WebKit.h>

static void pumpUntil(BOOL (^ready)(void)) {
    NSDate *deadline = [NSDate dateWithTimeIntervalSinceNow:8];
    while (!ready() && deadline.timeIntervalSinceNow > 0) {
        [NSRunLoop.mainRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.03]];
    }
}

static NSDictionary *readPage(WKWebView *view) {
    __block NSDictionary *result = nil;
    __block BOOL finished = NO;
    [view evaluateJavaScript:
        @"(() => {"
         "const canvas = document.querySelector('canvas');"
         "if (!canvas) return {};"
         "const pixels = canvas.getContext('2d').getImageData(canvas.width - 2, 100, 1, 1).data;"
         "return {width: innerWidth, height: innerHeight, density: devicePixelRatio,"
         "metrics: document.querySelector('output').value, edge: pixels[0], backing: canvas.width};"
         "})()"
        completionHandler:^(id value, NSError *error) {
            if ([value isKindOfClass:NSDictionary.class]) result = value;
            finished = YES;
        }];
    pumpUntil(^BOOL { return finished; });
    return result;
}

int main(int argc, const char *argv[]) {
    @autoreleasepool {
        if (argc != 2) return 2;
        [NSApplication sharedApplication];
        NSError *readError;
        NSString *html = [NSString stringWithContentsOfFile:@(argv[1]) encoding:NSUTF8StringEncoding error:&readError];
        if (!html) {
            NSLog(@"Couldn't read display check: %@", readError);
            return 2;
        }
        const NSSize sizes[] = {{1920, 1080}, {5760, 1080}, {4480, 1440}, {2868, 1780}, {900, 1600}, {1920, 1080}};
        WKWebViewConfiguration *configuration = [WKWebViewConfiguration new];
        configuration.websiteDataStore = WKWebsiteDataStore.nonPersistentDataStore;
        WKWebView *view = [[WKWebView alloc] initWithFrame:NSMakeRect(0, 0, sizes[0].width, sizes[0].height)
            configuration:configuration];
        [view loadHTMLString:html baseURL:nil];
        for (NSUInteger index = 0; index < sizeof(sizes) / sizeof(sizes[0]); index++) {
            NSSize size = sizes[index];
            [view setFrameSize:size];
            NSString *expected = [NSString stringWithFormat:@"%.0f × %.0f CSS px", size.width, size.height];
            NSDictionary *state = nil;
            NSDate *deadline = [NSDate dateWithTimeIntervalSinceNow:10];
            do {
                [NSRunLoop.mainRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.05]];
                state = readPage(view);
                if ([state[@"metrics"] hasPrefix:expected] && [state[@"edge"] intValue] > 100) break;
            } while (deadline.timeIntervalSinceNow > 0);
            if ([state[@"width"] doubleValue] != size.width || [state[@"height"] doubleValue] != size.height
                || ![state[@"metrics"] hasPrefix:expected] || [state[@"edge"] intValue] <= 100
                || [state[@"backing"] intValue] < size.width) {
                NSLog(@"Expected %@ and a painted right edge, got %@", expected, state);
                return 1;
            }
            puts([state[@"metrics"] UTF8String]);
        }
    }
}
