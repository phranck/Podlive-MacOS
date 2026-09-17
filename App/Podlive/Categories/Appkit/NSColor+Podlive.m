//
//  Created by Frank Gregor on 01/03/2017.
//  Copyright © 2017 cocoa:naut. All rights reserved.
//

#import "NSColor+Podlive.h"

// The player bar draws in one colour throughout, and these are the two weights it uses besides full
// strength: a control under the pointer, and the empty part of the volume slider.
static const CGFloat kPlayerHoverAlpha = 0.6;
static const CGFloat kPlayerTrackAlpha = 0.25;

@implementation NSColor (Podlive)

// MARK: - Account status

+ (NSColor *)userLoggedInStatusColor {
    return NSColor.systemGreenColor;
}

+ (NSColor *)userLoggedOutStatusColor {
    return NSColor.tertiaryLabelColor;
}

// MARK: - Subscriptions

// Podlive's own purple, not the system's. It marks a subscribed podcast, so it is a decision of the
// app rather than something to follow the platform on. The lighter variant is for the dark appearance,
// where the darker one disappears into the background.
+ (NSColor *)subscriptionColor {
    return [NSColor colorWithName:@"PodliveSubscription" dynamicProvider:^NSColor *(NSAppearance *appearance) {
        let aquaPurple = [NSColor colorWithSRGBRed:0.541 green:0.231 blue:0.608 alpha:1.0];
        let matchedName = [appearance bestMatchFromAppearancesWithNames:@[ NSAppearanceNameAqua, NSAppearanceNameDarkAqua ]];

        return ([matchedName isEqualToString:NSAppearanceNameDarkAqua]
                ? [aquaPurple highlightWithLevel:0.2]
                : aquaPurple);
    }];
}

// MARK: - Player

+ (NSColor *)playerForegroundColor {
    return NSColor.controlTextColor;
}

+ (NSColor *)playerForegroundHoverColor {
    return [NSColor.controlTextColor colorWithAlphaComponent:kPlayerHoverAlpha];
}

+ (NSColor *)playerTrackColor {
    return [NSColor.controlTextColor colorWithAlphaComponent:kPlayerTrackAlpha];
}

@end
