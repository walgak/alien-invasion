#import <CoreHaptics/CoreHaptics.h>
#import <UIKit/UIKit.h>
#import <objc/runtime.h>

// Godot 4.7's handheld API creates a new Core Haptics player for every request,
// including duration zero; it never stops preceding players. This app-local
// adapter gives the game's zero-duration cancellation its intended semantics.
// Public Core Haptics APIs only. No engine stop/restart or touch-thread waits.
static NSMutableArray<id<CHHapticPatternPlayer>> *SWPlayers;
static id<CHHapticPatternPlayer> (*SWCreatePlayer)(id, SEL, CHHapticPattern *, NSError **);
static void SWCancelPlayers(void) {
    @synchronized (SWPlayers) {
        for (id<CHHapticPatternPlayer> player in SWPlayers) {
            [player stopAtTime:CHHapticTimeImmediate error:NULL];
        }
        [SWPlayers removeAllObjects];
    }
}
static id<CHHapticPatternPlayer> SWTrackedPlayer(id engine, SEL selector, CHHapticPattern *pattern, NSError **error) {
    if (!pattern || pattern.duration <= 0.0) {
        SWCancelPlayers();
        if (error) *error = nil;
        return nil;
    }
    id<CHHapticPatternPlayer> player = SWCreatePlayer(engine, selector, pattern, error);
    if (player) {
        @synchronized (SWPlayers) {
            // All game requests are <=110 ms; keep a small bounded window for
            // overlapping impact/spawn transients, with no retained history.
            while (SWPlayers.count >= 8) [SWPlayers removeObjectAtIndex:0];
            [SWPlayers addObject:player];
        }
    }
    return player;
}
__attribute__((constructor)) static void SWInstallHapticCancellation(void) {
    if (@available(iOS 13.0, *)) {
        SWPlayers = [NSMutableArray new];
        Method method = class_getInstanceMethod(CHHapticEngine.class, @selector(createPlayerWithPattern:error:));
        SWCreatePlayer = (void *)method_setImplementation(method, (IMP)SWTrackedPlayer);
        [NSNotificationCenter.defaultCenter addObserverForName:UIApplicationWillResignActiveNotification object:nil queue:nil usingBlock:^(NSNotification *note) {
            SWCancelPlayers();
        }];
    }
}
