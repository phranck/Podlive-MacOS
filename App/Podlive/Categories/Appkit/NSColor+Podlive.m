//
//  Created by Frank Gregor on 01/03/2017.
//  Copyright © 2017 cocoa:naut. All rights reserved.
//

#import "NSColor+Podlive.h"

// The player bar draws in one colour throughout, and these are the two weights it uses besides full
// strength: a control under the pointer, and the empty part of the volume slider.
// Half of what a chosen control carries, so a hover reads as an offer rather than as a choice.
static const CGFloat kToolbarHoverAlpha = 0.5;

static const CGFloat kPlayerHoverAlpha = 0.6;
static const CGFloat kPlayerTrackAlpha = 0.25;

// The ring around the avatar is the system green taken down: less saturated so it sits beside a
// photograph rather than shouting over it, and a little darker so it does not glow.
static const CGFloat kSignedInSaturationScale = 0.55;
static const CGFloat kSignedInBrightnessScale = 0.85;

@implementation NSColor (Podlive)

// MARK: - Title bar

+ (NSColor *)toolbarSelectionColor {
    return NSColor.unemphasizedSelectedContentBackgroundColor;
}

+ (NSColor *)toolbarHoverColor {
    return [NSColor.unemphasizedSelectedContentBackgroundColor colorWithAlphaComponent:kToolbarHoverAlpha];
}


// MARK: - Account status

+ (NSColor *)userLoggedInStatusColor {
    return [NSColor colorWithName:@"PodliveSignedIn" dynamicProvider:^NSColor *(NSAppearance *appearance) {
        // The system green differs between the appearances, so it is read inside the one being drawn
        // and taken down from there rather than from a fixed pair of numbers.
        __block NSColor *mutedGreen = nil;
        [appearance performAsCurrentDrawingAppearance:^{
            let systemGreen = [NSColor.systemGreenColor colorUsingColorSpace:NSColorSpace.sRGBColorSpace];
            mutedGreen = [NSColor colorWithHue:systemGreen.hueComponent
                                    saturation:systemGreen.saturationComponent * kSignedInSaturationScale
                                    brightness:systemGreen.brightnessComponent * kSignedInBrightnessScale
                                         alpha:systemGreen.alphaComponent];
        }];

        return mutedGreen;
    }];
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

// MARK: - Channel detail

// The separator colour is meant for a hairline between two panes and disappears against the panel. The
// label colour at this weight reads as an edge without becoming a frame.
static const CGFloat kChannelDetailBorderAlpha = 0.35;

+ (NSColor *)channelDetailBorderColor {
    return [NSColor.labelColor colorWithAlphaComponent:kChannelDetailBorderAlpha];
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
