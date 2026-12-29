#import <Foundation/Foundation.h>

/// Plays touches made of any number of fingers. A stroke is a flat list: x, y, seconds, x, y, seconds...
/// Returns nil when done, or what went wrong.
NSString *_Nullable playStrokes(NSArray<NSArray<NSNumber *> *> *_Nonnull strokes);
