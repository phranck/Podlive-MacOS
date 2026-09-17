//
//  Created by Frank Gregor on 11/03/2017.
//  Copyright © 2017 cocoa:naut. All rights reserved.
//

#import "CCNLoginLogoutButton.h"
#import "NSColor+Podlive.h"

// The ring around the avatar that says whether anybody is signed in.
static const CGFloat kRingWidth = 2.0;

@implementation CCNLoginLogoutButton

+ (instancetype)buttonWithImage:(NSImage *)image actionHandler:(CCNButtonActionhandler)actionHandler {
    let theButton = CCNLoginLogoutButton.new;
    theButton.bordered      = NO;

    // An avatar arrives at whatever size the server sent it, so the button scales it to its own rather
    // than showing whatever part of it happens to fit.
    theButton.imageScaling  = NSImageScaleProportionallyUpOrDown;
    theButton.wantsLayer    = YES;
    theButton.loggedIn      = NO;
    theButton.image         = image;
    theButton.actionHandler = actionHandler;

    return theButton;
}

// The mask follows the button's own bounds. Taking it from the image left the avatar square whenever a
// new one arrived at a different size, because an image handed over later never laid the button out
// again and the radius stayed at whatever the one before it had needed.
- (void)layout {
    [super layout];

    self.layer.masksToBounds = YES;
    self.layer.cornerRadius = NSHeight(self.bounds) / 2;
}

- (void)drawRect:(NSRect)dirtyRect {
    [super drawRect:dirtyRect];

    // A stroke straddles its path, so the ring is inset by half its width. Drawn on the bounds itself
    // the outer half would fall outside them and the mask would cut it away, leaving a thin ring.
    let ringRect = NSInsetRect(self.bounds, kRingWidth / 2, kRingWidth / 2);
    let ringRadius = NSHeight(ringRect) / 2;

    let ringPath = [NSBezierPath bezierPathWithRoundedRect:ringRect xRadius:ringRadius yRadius:ringRadius];
    ringPath.lineWidth = kRingWidth;

    let ringColor = (self.isLoggedIn ? NSColor.userLoggedInStatusColor : NSColor.userLoggedOutStatusColor);
    [ringColor setStroke];
    [ringPath stroke];
}

// MARK: - Custom Accessors

- (void)setLoggedIn:(BOOL)loggedIn {
    if (_loggedIn == loggedIn) {
        return;
    }

    _loggedIn = loggedIn;

    // The ring is drawn here rather than by the button itself, so signing in or out has to ask for it.
    [self setNeedsDisplay:YES];
}

// An avatar fetched from the network arrives long after the button was built, and the ring is drawn
// over whatever image is showing.
- (void)setImage:(NSImage *)image {
    [super setImage:image];
    [self setNeedsDisplay:YES];
}

@end
