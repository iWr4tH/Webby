#import <Foundation/Foundation.h>

static inline BOOL WebbyCanRetry(NSError * _Nullable error, NSInteger status) {
	if (status >= 400) return status >= 502 && status <= 504;
	if (![error.domain isEqualToString:NSURLErrorDomain]) return NO;
	switch (error.code) {
		case NSURLErrorTimedOut:
		case NSURLErrorCannotFindHost:
		case NSURLErrorCannotConnectToHost:
		case NSURLErrorNetworkConnectionLost:
		case NSURLErrorDNSLookupFailed:
		case NSURLErrorNotConnectedToInternet:
			return YES;
		default:
			return NO;
	}
}

static inline NSInteger WebbyRetrySeconds(NSInteger attempt) {
	return attempt == 0 ? 10 : attempt == 1 ? 30 : 60;
}

static inline BOOL WebbyMissingSpanAddress(BOOL span, NSString * _Nonnull address) {
	return span && ![address stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet].length;
}
