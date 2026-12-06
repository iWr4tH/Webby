#import "WebbySaverURL.h"

NSURL *WebbySaverURL(NSString *value) {
	if (![value isKindOfClass:NSString.class]) {
		return nil;
	}

	NSString *trimmed = [value stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
	if (!trimmed.length) {
		return nil;
	}

	NSURLComponents *components = [NSURLComponents componentsWithString:trimmed];
	NSString *scheme = components.scheme.lowercaseString;
	if (
		(![scheme isEqualToString:@"https"] && ![scheme isEqualToString:@"http"])
		|| !components.host.length
		|| components.user
		|| components.password
	) {
		return nil;
	}

	return components.URL;
}

NSURL *WebbySaverEffectiveURL(NSString *savedAddress, NSString *builtInAddress) {
	return WebbySaverURL(savedAddress ?: builtInAddress);
}

NSURL *WebbySaverDisplayURL(NSURL *defaultURL, NSDictionary<NSString *, NSString *> *assignments,
	NSString *displayID, BOOL useSharedWebsite) {
	if (useSharedWebsite || !displayID) {
		return defaultURL;
	}
	id assigned = assignments[displayID];
	return [assigned isKindOfClass:NSString.class] ? WebbySaverURL(assigned) ?: defaultURL : defaultURL;
}
