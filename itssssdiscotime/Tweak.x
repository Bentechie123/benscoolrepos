// itssssdiscotime - flashes random colors over the whole screen.
// The "Enable Disco" switch in Settings turns it on and off without a respring.
// With "Play Music" on, it also plays songs from the Music app while the disco is on.

#import <UIKit/UIKit.h>
#import <MediaPlayer/MediaPlayer.h>

#define PREFS_DOMAIN CFSTR("com.techieben.itssssdiscotime")
#define PREFS_CHANGED CFSTR("com.techieben.itssssdiscotime/prefschanged")

static BOOL discoEnabled = YES;
static BOOL overApps = NO;
static BOOL playMusic = NO;
static BOOL shuffleMusic = YES;
static BOOL springBoardReady = NO;
static UIWindow *discoWindow = nil;
static NSTimer *discoTimer = nil;

// What the music side was last told to do, so we only start or stop music when
// something actually changes (not every time any setting is touched).
static BOOL musicWanted = NO;
// YES while music is playing because the disco started it. We only pause music we started.
static BOOL musicStartedByDisco = NO;

static BOOL boolPref(CFStringRef key, BOOL fallback) {
    CFPropertyListRef value = CFPreferencesCopyAppValue(key, PREFS_DOMAIN);
    BOOL result = value ? [(__bridge id)value boolValue] : fallback;
    if (value) CFRelease(value);
    return result;
}

static void loadPrefs(void) {
    // CFPreferences works on every iOS version; reading the .plist file directly
    // can return stale values on iOS 8+ because cfprefsd caches them.
    CFPreferencesAppSynchronize(PREFS_DOMAIN);
    discoEnabled = boolPref(CFSTR("enabled"), YES);
    overApps = boolPref(CFSTR("overApps"), NO);
    playMusic = boolPref(CFSTR("playMusic"), NO);
    shuffleMusic = boolPref(CFSTR("shuffleMusic"), YES);
}

// Private SpringBoard method (iOS 5-10): the app on screen, or nil on the
// home screen / lock screen.
@interface UIApplication (DiscoPrivate)
- (id)_accessibilityFrontMostApplication;
@end

static BOOL appIsOpen(void) {
    UIApplication *springBoard = [UIApplication sharedApplication];
    if (![springBoard respondsToSelector:@selector(_accessibilityFrontMostApplication)]) return NO;
    return [springBoard _accessibilityFrontMostApplication] != nil;
}

// Since iOS 6, touches are routed by whichever window is on top, even across
// apps. A SpringBoard window over an open app swallows every tap, which made
// apps look frozen. _ignoresHitTest (private UIWindow method) asks the system
// to skip this window when routing touches, so they reach the app underneath.
@interface DiscoWindow : UIWindow
@end

@implementation DiscoWindow
- (BOOL)_ignoresHitTest {
    return YES;
}
@end

// NSTimer needs an object target, so this small class does the color changes.
@interface DiscoTicker : NSObject
+ (instancetype)shared;
- (void)tick:(NSTimer *)timer;
@end

@implementation DiscoTicker
+ (instancetype)shared {
    static DiscoTicker *ticker = nil;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ ticker = [DiscoTicker new]; });
    return ticker;
}

- (void)tick:(NSTimer *)timer {
    // Unless "Show Over Apps" is on, only show the disco on the home screen and
    // lock screen, so it can never sit on top of an app.
    BOOL hide = !overApps && appIsOpen();
    if (discoWindow.hidden != hide) discoWindow.hidden = hide;
    if (hide) return;

    CGFloat r = arc4random_uniform(256) / 255.0;
    CGFloat g = arc4random_uniform(256) / 255.0;
    CGFloat b = arc4random_uniform(256) / 255.0;
    discoWindow.backgroundColor = [UIColor colorWithRed:r green:g blue:b alpha:1.0];
}
@end

static void startDisco(void) {
    if (!discoWindow) {
        // A window of our own sits above everything and covers the whole screen,
        // so we don't depend on SpringBoard's keyWindow existing yet.
        discoWindow = [[DiscoWindow alloc] initWithFrame:[UIScreen mainScreen].bounds];
        discoWindow.windowLevel = UIWindowLevelStatusBar + 100;
        discoWindow.userInteractionEnabled = NO; // touches pass through to the screen below
        discoWindow.alpha = 0.3;
    }
    discoWindow.hidden = !overApps && appIsOpen();

    if (!discoTimer) {
        discoTimer = [NSTimer scheduledTimerWithTimeInterval:0.1
                                                      target:[DiscoTicker shared]
                                                    selector:@selector(tick:)
                                                    userInfo:nil
                                                     repeats:YES];
    }
}

static void stopDisco(void) {
    // Stop the timer completely when off so it doesn't drain the battery.
    [discoTimer invalidate];
    discoTimer = nil;
    discoWindow.hidden = YES;
}

// The shared Music app player. iOS 8+ calls it systemMusicPlayer; iOS 5-7 only
// have iPodMusicPlayer (still present, but deprecated, on 8-10).
static MPMusicPlayerController *musicPlayer(void) {
    Class cls = [MPMusicPlayerController class];
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
#pragma clang diagnostic ignored "-Wunguarded-availability"
    if ([cls respondsToSelector:@selector(systemMusicPlayer)]) return [cls systemMusicPlayer];
    return [cls iPodMusicPlayer];
#pragma clang diagnostic pop
}

static void startMusic(void) {
    MPMusicPlayerController *player = musicPlayer();
    // Already playing something? Leave it alone rather than switching songs.
    if (player.playbackState == MPMusicPlaybackStatePlaying) return;
    // Nothing queued yet: queue every song in the library.
    if (!player.nowPlayingItem) [player setQueueWithQuery:[MPMediaQuery songsQuery]];
    player.shuffleMode = shuffleMusic ? MPMusicShuffleModeSongs : MPMusicShuffleModeOff;
    [player play];
    musicStartedByDisco = YES;
}

static void stopMusic(void) {
    if (!musicStartedByDisco) return;
    musicStartedByDisco = NO;
    MPMusicPlayerController *player = musicPlayer();
    if (player.playbackState == MPMusicPlaybackStatePlaying) [player pause];
}

// atLaunch: SpringBoard just started, so give the media system a moment first.
static void applyPrefs(BOOL atLaunch) {
    if (!springBoardReady) return;
    if (discoEnabled) {
        startDisco();
    } else {
        stopDisco();
    }

    BOOL wantMusic = discoEnabled && playMusic;
    if (wantMusic && !musicWanted) {
        if (atLaunch) {
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(4 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                if (musicWanted) startMusic();
            });
        } else {
            startMusic();
        }
    } else if (!wantMusic && musicWanted) {
        stopMusic();
    } else if (wantMusic && musicStartedByDisco) {
        // Only the Shuffle switch changed: update it on the music that's playing.
        musicPlayer().shuffleMode = shuffleMusic ? MPMusicShuffleModeSongs : MPMusicShuffleModeOff;
    }
    musicWanted = wantMusic;
}

static void prefsChanged(CFNotificationCenterRef center, void *observer, CFStringRef name,
                         const void *object, CFDictionaryRef userInfo) {
    loadPrefs();
    dispatch_async(dispatch_get_main_queue(), ^{ applyPrefs(NO); });
}

%hook SpringBoard

- (void)applicationDidFinishLaunching:(id)application {
    %orig;
    springBoardReady = YES;
    dispatch_async(dispatch_get_main_queue(), ^{ applyPrefs(YES); });
}

%end

%ctor {
    loadPrefs();
    CFNotificationCenterAddObserver(CFNotificationCenterGetDarwinNotifyCenter(),
                                    NULL,
                                    prefsChanged,
                                    PREFS_CHANGED,
                                    NULL,
                                    CFNotificationSuspensionBehaviorCoalesce);
}
