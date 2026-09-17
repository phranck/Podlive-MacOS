//
//  Created by Frank Gregor on 04/03/2017.
//  Copyright © 2017 cocoa:naut. All rights reserved.
//

#import "NSAppearance+Podlive.h"

static NSString *const kAppearanceModeKey = @"CCNAppearanceMode";

// Installations from before this setting became a mode hold an appearance name under this key. It is
// read once, translated, and removed.
static NSString *const kLegacyAppearanceNameKey = @"CCNCurrentAppearance";

@implementation NSAppearance (Podlive)

+ (CCNApplicationAppearance)applicationAppearance {
    let defaults = NSUserDefaults.standardUserDefaults;

    if (![defaults objectForKey:kAppearanceModeKey]) {
        self.applicationAppearance = [self appearanceCarriedOverFromDefaults];
    }

    return [defaults integerForKey:kAppearanceModeKey];
}

+ (void)setApplicationAppearance:(CCNApplicationAppearance)applicationAppearance {
    [NSUserDefaults.standardUserDefaults setInteger:applicationAppearance forKey:kAppearanceModeKey];

    [self applyApplicationAppearance];
}

// One appearance for the whole application. AppKit hands it down to every window, sheet and popover,
// including the ones opened afterwards, so there is nothing to set per window.
+ (void)applyApplicationAppearance {
    switch (self.applicationAppearance) {
        case CCNApplicationAppearanceLight:
            NSApp.appearance = [NSAppearance appearanceNamed:NSAppearanceNameAqua];
            break;

        case CCNApplicationAppearanceDark:
            NSApp.appearance = [NSAppearance appearanceNamed:NSAppearanceNameDarkAqua];
            break;

        case CCNApplicationAppearanceAuto:
            // No appearance of its own is what makes an application follow the system, and keep
            // following it when it switches at sunset.
            NSApp.appearance = nil;
            break;
    }
}

// MARK: - Private Helper

+ (CCNApplicationAppearance)appearanceCarriedOverFromDefaults {
    let defaults = NSUserDefaults.standardUserDefaults;
    let storedName = [defaults stringForKey:kLegacyAppearanceNameKey];

    if (!storedName) {
        return CCNApplicationAppearanceAuto;
    }

    [defaults removeObjectForKey:kLegacyAppearanceNameKey];

    // NSAppearanceNameVibrantDark is what the dark choice used to be written as.
    let choseDark = ([storedName isEqualToString:NSAppearanceNameVibrantDark] ||
                     [storedName isEqualToString:NSAppearanceNameDarkAqua]);

    return (choseDark ? CCNApplicationAppearanceDark : CCNApplicationAppearanceLight);
}

@end
