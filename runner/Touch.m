#import "Touch.h"
#import <XCTest/XCTest.h>

// XCUITest's own multi-touch events. Private, so they are looked up by name and checked before use.
@protocol PointerPath
- (id)initForTouchAtPoint:(CGPoint)p offset:(double)t;
- (void)moveToPoint:(CGPoint)p atOffset:(double)t;
- (void)liftUpAtOffset:(double)t;
@end
@protocol EventRecord
- (id)initWithName:(NSString *)name interfaceOrientation:(NSInteger)o;
- (void)addPointerEventPath:(id)path;
@end
@protocol Synthesizer
- (void)synthesizeEvent:(id)record completion:(void (^)(BOOL ok, NSError *error))done;
@end

NSString *playStrokes(NSArray<NSArray<NSNumber *> *> *strokes) {
  Class Path = NSClassFromString(@"XCPointerEventPath"), Record = NSClassFromString(@"XCSynthesizedEventRecord");
  SEL get = NSSelectorFromString(@"eventSynthesizer");
  if (!Path || !Record || ![XCUIDevice.sharedDevice respondsToSelector:get]) return @"this Xcode has no multi-touch events";
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Warc-performSelector-leaks"
  id<Synthesizer> synth = [XCUIDevice.sharedDevice performSelector:get];
#pragma clang diagnostic pop

  id<EventRecord> record = [(id<EventRecord>)[Record alloc] initWithName:@"strokes" interfaceOrientation:1];
  double end = 0;
  for (NSArray<NSNumber *> *s in strokes) {
    if (s.count < 3 || s.count % 3) return @"a stroke needs x,y,seconds for every point";
    double t = s[2].doubleValue;
    id<PointerPath> path = [(id<PointerPath>)[Path alloc] initForTouchAtPoint:CGPointMake(s[0].doubleValue, s[1].doubleValue) offset:t];
    for (NSUInteger i = 3; i < s.count; i += 3) {
      if (s[i + 2].doubleValue <= t) return @"seconds must go up within a stroke";
      t = s[i + 2].doubleValue;
      [path moveToPoint:CGPointMake(s[i].doubleValue, s[i + 1].doubleValue) atOffset:t];
    }
    [path liftUpAtOffset:t + 0.01];
    [record addPointerEventPath:path];
    end = MAX(end, t);
  }

  dispatch_semaphore_t wait = dispatch_semaphore_create(0);
  __block NSString *problem = nil;
  [synth synthesizeEvent:record completion:^(BOOL ok, NSError *error) {
    if (!ok) problem = error.localizedDescription ?: @"the phone refused the touches";
    dispatch_semaphore_signal(wait);
  }];
  if (dispatch_semaphore_wait(wait, dispatch_time(DISPATCH_TIME_NOW, (int64_t)((end + 15) * NSEC_PER_SEC)))) return @"the touches never finished";
  return problem;
}
