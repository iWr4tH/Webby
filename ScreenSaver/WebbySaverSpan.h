#import <Foundation/Foundation.h>

/// The shared canvas expressed in the selected display's local, bottom-left-origin coordinates.
/// Returns NSZeroRect when that display is outside the selection.
NSRect WebbySaverSpanFrame(NSRect display, NSArray<NSValue *> *selectedDisplays);
