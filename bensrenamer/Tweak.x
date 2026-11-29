// Ben's Renamer - give home screen apps your own names.
// Settings -> Ben's Renamer has rename slots: type an app's current name and
// the name you want. Only the label under the icon changes; the app itself
// doesn't. Supports iOS 5 through 10.

#import <UIKit/UIKit.h>

#define PREFS_DOMAIN CFSTR("com.techieben.bensrenamer")
#define PREFS_PATH @"/var/mobile/Library/Preferences/com.techieben.bensrenamer.plist"
#define PREFS_CHANGED CFSTR("com.techieben.bensrenamer/prefschanged")
#define RESPRING CFSTR("com.techieben.bensrenamer/respring")
#define SLOT_COUNT 8

// Private SpringBoard method (iOS 5-10) that restarts SpringBoard cleanly.
@interface UIApplication (BensRenamer)
- (void)_relaunchSpringBoardNow;
@end

static BOOL tweakEnabled = YES;
static NSDictionary *renames = nil; // lowercased current name -> new name

static NSString *trimmed(id value) {
    if (![value isKindOfClass:[NSString class]]) return nil;
    return [value stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
}

static void loadPrefs(void) {
    CFPreferencesAppSynchronize(PREFS_DOMAIN);
    NSDictionary *file = [NSDictionary dictionaryWithContentsOfFile:PREFS_PATH];
    id (^prefValue)(NSString *) = ^id(NSString *key) {
        CFPropertyListRef value = CFPreferencesCopyAppValue((__bridge CFStringRef)key, PREFS_DOMAIN);
        if (value) return (__bridge_transfer id)value;
        return file[key];
    };

    id enabled = prefValue(@"enabled");
    tweakEnabled = enabled ? [enabled boolValue] : YES;

    NSMutableDictionary *map = [NSMutableDictionary dictionary];
    for (int i = 1; i <= SLOT_COUNT; i++) {
        NSString *from = trimmed(prefValue([NSString stringWithFormat:@"from%d", i]));
        NSString *to = trimmed(prefValue([NSString stringWithFormat:@"to%d", i]));
        if (from.length && to.length) map[from.lowercaseString] = to;
    }
    renames = [map copy];
}

static NSString *renamed(NSString *original) {
    if (!tweakEnabled || renames.count == 0 || ![original isKindOfClass:[NSString class]]) return original;
    return renames[original.lowercaseString] ?: original;
}

%hook SBApplicationIcon

// iOS 5-8: the name shown under the icon.
- (id)displayName {
    return renamed(%orig);
}

// iOS 7-10: same, but asked per place the icon appears (home screen, dock, folder).
- (id)displayNameForLocation:(int)location {
    return renamed(%orig);
}

%end

static void prefsChanged(CFNotificationCenterRef center, void *observer, CFStringRef name,
                         const void *object, CFDictionaryRef userInfo) {
    loadPrefs();
}

// The Settings page's "Apply" button asks for a respring so every icon picks up its new name.
static void respringRequested(CFNotificationCenterRef center, void *observer, CFStringRef name,
                              const void *object, CFDictionaryRef userInfo) {
    dispatch_async(dispatch_get_main_queue(), ^{
        UIApplication *springBoard = [UIApplication sharedApplication];
        if ([springBoard respondsToSelector:@selector(_relaunchSpringBoardNow)]) {
            [springBoard _relaunchSpringBoardNow];
        } else {
            exit(0); // launchd starts SpringBoard again
        }
    });
}

%ctor {
    loadPrefs();
    CFNotificationCenterRef darwin = CFNotificationCenterGetDarwinNotifyCenter();
    CFNotificationCenterAddObserver(darwin, NULL, prefsChanged, PREFS_CHANGED, NULL,
                                    CFNotificationSuspensionBehaviorCoalesce);
    CFNotificationCenterAddObserver(darwin, NULL, respringRequested, RESPRING, NULL,
                                    CFNotificationSuspensionBehaviorDeliverImmediately);
}
