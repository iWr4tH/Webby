#import "../ScreenSaver/WebbySaverURL.h"

int main(void) {
	@autoreleasepool {
		assert([WebbySaverURL(@"  https://example.org/clock  ").absoluteString
			isEqualToString:@"https://example.org/clock"]);
		assert(WebbySaverURL(@"http://localhost:8080") != nil);
		assert(WebbySaverURL(@"https://") == nil);
		assert(WebbySaverURL(@"https://user:password@example.org") == nil);
		assert(WebbySaverURL(@"file:///Users/test/index.html") == nil);
		assert(WebbySaverURL(@"javascript:alert(1)") == nil);
		assert(WebbySaverURL(nil) == nil);
		assert([WebbySaverEffectiveURL(nil, @"https://default.example/").host isEqualToString:@"default.example"]);
		assert([WebbySaverEffectiveURL(@"https://selected.example/", @"https://default.example/").host isEqualToString:@"selected.example"]);
		assert(WebbySaverEffectiveURL(@"", @"https://default.example/") == nil);
		assert(WebbySaverEffectiveURL(nil, @"") == nil);
		NSDictionary *assigned = @{@"LEFT": @"https://left.example/", @"RIGHT": @"https://right.example/", @"BAD": @"file:///x"};
		NSURL *base = WebbySaverURL(@"https://default.example/");
		assert([WebbySaverDisplayURL(base, assigned, @"LEFT", NO).host isEqualToString:@"left.example"]);
		assert([WebbySaverDisplayURL(base, assigned, @"RIGHT", NO).host isEqualToString:@"right.example"]);
		assert(WebbySaverDisplayURL(base, assigned, @"LEFT", YES) == base);
		assert(WebbySaverDisplayURL(base, assigned, @"NEW", NO) == base);
		assert(WebbySaverDisplayURL(base, assigned, @"BAD", NO) == base);
		puts("Screen saver URL tests passed.");
	}
}
