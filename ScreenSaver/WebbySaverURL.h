#import <Foundation/Foundation.h>

NSURL * _Nullable WebbySaverURL(NSString * _Nullable value);
NSURL * _Nullable WebbySaverEffectiveURL(NSString * _Nullable savedAddress, NSString * _Nullable builtInAddress);
NSURL * _Nullable WebbySaverDisplayURL(NSURL * _Nullable defaultURL, NSDictionary<NSString *, NSString *> * _Nullable assignments,
	NSString * _Nullable displayID, BOOL useSharedWebsite);
