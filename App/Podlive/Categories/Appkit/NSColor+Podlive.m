//
//  Created by Frank Gregor on 01/03/2017.
//  Copyright © 2017 cocoa:naut. All rights reserved.
//

#import "NSColor+Podlive.h"
#import "NSAppearance+Podlive.h"

// The player bar draws in one colour throughout, and these are the two weights it uses besides full
// strength: a control under the pointer, and the empty part of the volume slider.
static const CGFloat kPlayerHoverAlpha = 0.6;
static const CGFloat kPlayerTrackAlpha = 0.25;

@implementation NSColor (Podlive)

// Every colour below exists once for each appearance. Keeping the choice in one place is what stops
// a pair from drifting apart, which is invisible until somebody switches appearance.
+ (NSColor *)ccn_colorForAqua:(NSColor *)aquaColor dark:(NSColor *)darkColor {
    return (NSAppearance.applicationAppearance == CCNApplicationAppearanceDark ? darkColor : aquaColor);
}

// MARK: - Window Toolbar

+ (NSColor *)userLoggedInStatusColor {
    return [self ccn_colorForAqua:PodliveDefaultStyleKit.userLoggedInStatusColor
                             dark:PodliveDefaultStyleKit.userLoggedInStatusDarkColor];
}

+ (NSColor *)userLoggedOutStatusColor {
    return [self ccn_colorForAqua:PodliveDefaultStyleKit.userLoggedOutStatusColor
                             dark:PodliveDefaultStyleKit.userLoggedOutStatusDarkColor];
}

// MARK: - Grid Items

+ (NSColor *)gridItemSubscriptionBadgeColor {
    return [self ccn_colorForAqua:PodliveDefaultStyleKit.gridItemSubscriptionBadgeColor
                             dark:PodliveDefaultStyleKit.gridItemSubscriptionBadgeDarkColor];
}

+ (NSColor *)gridItemSelectionForegroundColor {
    return [self ccn_colorForAqua:PodliveDefaultStyleKit.gridItemSelectionForegroundColor
                             dark:PodliveDefaultStyleKit.gridItemSelectionForegroundDarkColor];
}

// MARK: - Grid Section

+ (NSColor *)gridSectionHeaderColor {
    return [self ccn_colorForAqua:PodliveDefaultStyleKit.gridSectionHeaderColor
                             dark:PodliveDefaultStyleKit.gridSectionHeaderDarkColor];
}

+ (NSColor *)gridSectionHeaderTextColor {
    return [self ccn_colorForAqua:PodliveDefaultStyleKit.gridSectionHeaderTextColor
                             dark:PodliveDefaultStyleKit.gridSectionHeaderTextDarkColor];
}

// MARK: - Grid DetailView

+ (NSColor *)gridItemDetailColor {
    return [self ccn_colorForAqua:PodliveDefaultStyleKit.gridItemDetailColor
                             dark:PodliveDefaultStyleKit.gridItemDetailDarkColor];
}

+ (NSColor *)gridItemDetailTextColor {
    return [self ccn_colorForAqua:PodliveDefaultStyleKit.gridItemDetailTextColor
                             dark:PodliveDefaultStyleKit.gridItemDetailTextDarkColor];
}

+ (NSColor *)gridItemDetailTopLineColor {
    return [self ccn_colorForAqua:PodliveDefaultStyleKit.gridItemDetailTopLineColor
                             dark:PodliveDefaultStyleKit.gridItemDetailTopLineDarkColor];
}

+ (NSColor *)gridItemDetailBottomLineColor {
    return [self ccn_colorForAqua:PodliveDefaultStyleKit.gridItemDetailBottomLineColor
                             dark:PodliveDefaultStyleKit.gridItemDetailBottomLineDarkColor];
}

// MARK: - Player

// The system's own foreground, so the bar follows the appearance without a palette of its own to keep
// in step with it. Everything else in the player is this colour at a different weight.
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
