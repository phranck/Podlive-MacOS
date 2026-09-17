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

+ (NSColor *)subscriptionColor {
    return NSColor.systemPurpleColor;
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
