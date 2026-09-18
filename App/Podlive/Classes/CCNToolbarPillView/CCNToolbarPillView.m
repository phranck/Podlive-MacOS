//
//  Created by Frank Gregor on 18/09/2026.
//  Copyright © 2026 cocoa:naut. All rights reserved.
//

#import "CCNToolbarPillView.h"

@interface CCNToolbarPillView ()
@property (nonatomic, assign) CCNToolbarPillStyle style;
@end

@implementation CCNToolbarPillView

// Positioned by its frame, because what lies over it moves it about: the choice slides from one segment
// to the next and the search widens. Auto Layout would need the frame re-derived every time.
+ (instancetype)pillViewWithStyle:(CCNToolbarPillStyle)style {
    let pill = [[self alloc] initWithFrame:NSZeroRect];
    pill.style = style;

    return pill;
}

// MARK: - NSView

// A pill is decoration. Whatever lies over it is what answers the mouse.
- (NSView *)hitTest:(NSPoint)point {
    return nil;
}

// A translucent colour rather than an NSVisualEffectView, and both were tried on this bar.
//
// A vibrancy view will not lie behind anything it does not hold itself, so the mark on the chosen
// segment disappeared under it and the search field lost its symbol and its placeholder the moment it
// opened. It also puts everything around it into a vibrant context, where a hierarchical symbol keeps
// only its brightest layer, which left the marks beside it half gone whenever the window was inactive.
//
// These two colours are translucent and follow the appearance, so the frost of the title bar comes
// through them and the surface reads as part of the bar rather than as paint laid on top of it.
- (void)drawRect:(NSRect)dirtyRect {
    let color = (self.style == CCNToolbarPillStyleSelection
                 ? NSColor.tertiaryLabelColor
                 : NSColor.quaternaryLabelColor);

    let pillPath = [NSBezierPath bezierPathWithRoundedRect:self.bounds
                                                   xRadius:self.cornerRadius
                                                   yRadius:self.cornerRadius];
    [color setFill];
    [pillPath fill];
}

// MARK: - Custom Accessors

- (void)setCornerRadius:(CGFloat)cornerRadius {
    _cornerRadius = cornerRadius;
    [self setNeedsDisplay:YES];
}

@end
