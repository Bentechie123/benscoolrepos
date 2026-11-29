// Settings page for Ben's Renamer: rename slots (from Resources/Root.plist)
// plus an "Apply" button that restarts SpringBoard so new names show up.

#import <Preferences/PSListController.h>

@interface BRNRootListController : PSListController
@end

@implementation BRNRootListController

- (NSArray *)specifiers {
    if (!_specifiers) {
        _specifiers = [self loadSpecifiersFromPlistName:@"Root" target:self];
    }
    return _specifiers;
}

- (void)applyAndRespring {
    // Finish editing so the name being typed is saved before SpringBoard restarts.
    [self.view endEditing:YES];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        CFNotificationCenterPostNotification(CFNotificationCenterGetDarwinNotifyCenter(),
                                             CFSTR("com.techieben.bensrenamer/respring"), NULL, NULL, true);
    });
}

@end
