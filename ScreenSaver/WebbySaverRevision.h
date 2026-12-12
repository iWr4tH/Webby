#import <math.h>

// Both editors must advance past the last known save, even if the clock moves
// backwards. Use the smallest possible increment to avoid accumulating seconds.
static inline double WebbyNextRevision(double previous, double now) {
	return fmax(now, nextafter(previous, INFINITY));
}
