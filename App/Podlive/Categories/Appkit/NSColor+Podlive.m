//
//  Created by Frank Gregor on 01/03/2017.
//  Copyright © 2017 cocoa:naut. All rights reserved.
//

#import "NSColor+Podlive.h"
#import "NSAppearance+Podlive.h"

@implementation NSColor (Podlive)

// Every colour below exists once for each appearance. Keeping the choice in one place is what stops
// a pair from drifting apart, which is invisible until somebody switches appearance.
+ (NSColor *)ccn_colorForAqua:(NSColor *)aquaColor dark:(NSColor *)darkColor {
    return (NSAppearance.applicationAppearance == CCNApplicationAppearanceDark ? darkColor : aquaColor);
}

// MARK: - General

+ (NSColor *)podliveBaseColor {
    return PodliveDefaultStyleKit.podliveBaseColor;
}

+ (NSColor *)trialRemainingColor {
    return PodliveDefaultStyleKit.trialRemainingColor;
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

+ (NSColor *)controlLightTextColor {
    return [self ccn_colorForAqua:PodliveDefaultStyleKit.controlTextColor
                             dark:PodliveDefaultStyleKit.controlTextDarkColor];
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

+ (NSColor *)gridItemSelectionBackgroundColor {
    return [self ccn_colorForAqua:PodliveDefaultStyleKit.gridItemSelectionBackgroundColor
                             dark:PodliveDefaultStyleKit.gridItemSelectionBackgroundDarkColor];
}

+ (NSColor *)gridItemDetailMarkerColor {
    return [self ccn_colorForAqua:PodliveDefaultStyleKit.gridItemDetailMarkerColor
                             dark:PodliveDefaultStyleKit.gridItemDetailMarkerDarkColor];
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

+ (NSColor *)playerBackgroundColor {
    return [self ccn_colorForAqua:PodliveDefaultStyleKit.playerBackgroundColor
                             dark:PodliveDefaultStyleKit.playerBackgroundDarkColor];
}

+ (NSColor *)playerTextColor {
    return [self ccn_colorForAqua:PodliveDefaultStyleKit.playerTextColor
                             dark:PodliveDefaultStyleKit.playerTextDarkColor];
}

+ (NSColor *)playerLightenColor {
    return [self ccn_colorForAqua:PodliveDefaultStyleKit.playerLightenColor
                             dark:PodliveDefaultStyleKit.playerLightenDarkColor];
}

+ (NSColor *)playerDarkenColor {
    return [self ccn_colorForAqua:PodliveDefaultStyleKit.playerDarkenColor
                             dark:PodliveDefaultStyleKit.playerDarkenDarkColor];
}

// MARK: - Player Controls

+ (NSColor *)playerButtonBackgroundColor {
    return [self ccn_colorForAqua:PodliveDefaultStyleKit.playerButtonBackgroundColor
                             dark:PodliveDefaultStyleKit.playerButtonBackgroundDarkColor];
}

+ (NSColor *)playerButtonBorderColor {
    return [self ccn_colorForAqua:PodliveDefaultStyleKit.playerButtonBorderColor
                             dark:PodliveDefaultStyleKit.playerButtonBorderDarkColor];
}

+ (NSColor *)playerButtonHighlightColor {
    return [self ccn_colorForAqua:PodliveDefaultStyleKit.playerButtonHighlightColor
                             dark:PodliveDefaultStyleKit.playerButtonHighlightDarkColor];
}

@end
