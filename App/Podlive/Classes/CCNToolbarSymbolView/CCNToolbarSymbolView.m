//
//  Created by Frank Gregor on 18/09/2026.
//  Copyright © 2026 cocoa:naut. All rights reserved.
//

#import "CCNToolbarSymbolView.h"
#import "NSImage+Podlive.h"

@implementation CCNToolbarSymbolView

+ (instancetype)symbolViewNamed:(NSString *)symbolName
                      inkHeight:(CGFloat)inkHeight
                          color:(NSColor *)color
                    description:(NSString *)description {
    let view = CCNToolbarSymbolView.new;
    view.imageScaling = NSImageScaleNone;
    view.accessibilityLabel = description;
    view->_symbolName = [symbolName copy];
    view->_color = color;
    view->_inkHeight = inkHeight;
    [view rebuild];

    return view;
}

- (void)dealloc {
    [NSNotificationCenter.defaultCenter removeObserver:self];
}

// MARK: - NSView

// The notifications are per window, so they are hung on whichever window this ends up in.
- (void)viewDidMoveToWindow {
    [super viewDidMoveToWindow];

    let center = NSNotificationCenter.defaultCenter;
    [center removeObserver:self];

    if (!self.window) {
        return;
    }

    for (NSNotificationName name in @[ NSWindowDidBecomeKeyNotification, NSWindowDidResignKeyNotification,
                                       NSWindowDidBecomeMainNotification, NSWindowDidResignMainNotification ]) {
        [center addObserver:self selector:@selector(rebuild) name:name object:self.window];
    }

    [self rebuild];
}

// A symbol holds the colour it was made with, so it is made again when the appearance changes rather
// than once and for all.
- (void)viewDidChangeEffectiveAppearance {
    [super viewDidChangeEffectiveAppearance];

    [self rebuild];
}

// MARK: - Custom Accessors

- (void)setSymbolName:(NSString *)symbolName {
    _symbolName = [symbolName copy];
    [self rebuild];
}

- (void)setColor:(NSColor *)color {
    _color = color;
    [self rebuild];
}

- (void)setInkHeight:(CGFloat)inkHeight {
    _inkHeight = inkHeight;
    [self rebuild];
}

// MARK: - Private

- (void)rebuild {
    if (self.symbolName.length == 0) {
        return;
    }

    // A window that has never been on screen counts as the active one, so a symbol built before the
    // window appears is not the held-back version.
    let active = (self.window == nil || self.window.isKeyWindow || self.window.isMainWindow);

    // Behind another window every mark is drawn the same: one colour, at full strength. The toolbar
    // holds its contents back on top of whatever they were given, and a mark that was already a shade
    // back disappears outright under that. Which control is chosen is still said by the surface it
    // stands on, so nothing is lost by the marks agreeing for as long as the window is not in front.
    self.image = (active
                  ? [NSImage hierarchicalSymbolNamed:self.symbolName
                                           inkHeight:self.inkHeight
                                               color:self.color
                                         description:self.accessibilityLabel]
                  : [NSImage monochromeSymbolNamed:self.symbolName
                                         inkHeight:self.inkHeight
                                             color:NSColor.labelColor
                                       description:self.accessibilityLabel]);

    [self.superview setNeedsLayout:YES];
}

@end
