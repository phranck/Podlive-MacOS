//
//  Created by Frank Gregor on 11/03/2017.
//  Copyright © 2017 cocoa:naut. All rights reserved.
//

#import "CCNLoginLogoutButton.h"
#import "NSColor+Podlive.h"
#import "NSImage+Podlive.h"
#import "NSView+Podlive.h"
#import "CCNToolbarPillView.h"
#import "CCNToolbarSymbolView.h"

@interface CCNLoginLogoutButton ()
@property (nonatomic, strong) NSTrackingArea *tracker;
@property (nonatomic, assign, getter=isMouseHovered) BOOL mouseHovered;
@property (nonatomic, strong) CCNToolbarPillView *pill;
@property (nonatomic, strong) CCNToolbarSymbolView *symbolView;
@end

@implementation CCNLoginLogoutButton

+ (instancetype)buttonWithImage:(NSImage *)image actionHandler:(CCNButtonActionhandler)actionHandler {
    let theButton = CCNLoginLogoutButton.new;
    theButton.bordered      = NO;

    // An avatar arrives at whatever size the server sent it, so the button scales it to its own rather
    // than showing whatever part of it happens to fit.
    theButton.imageScaling  = NSImageScaleProportionallyUpOrDown;
    theButton.wantsLayer    = YES;
    theButton.image         = image;
    theButton.actionHandler = actionHandler;

    // The surface goes in first and the mark on top of it, because a view draws its subviews over
    // whatever it draws itself.
    theButton.pill = [CCNToolbarPillView pillViewWithStyle:CCNToolbarPillStyleHover];
    theButton.pill.hidden = YES;
    [theButton addSubview:theButton.pill];

    theButton.symbolView = [CCNToolbarSymbolView symbolViewNamed:@""
                                                       inkHeight:kCCNToolbarSymbolInkHeight
                                                           color:NSColor.secondaryLabelColor
                                                     description:nil];
    theButton.symbolView.hidden = YES;
    [theButton addSubview:theButton.symbolView];

    return theButton;
}

// A button showing a symbol has nothing to take a size from: NSButton measures its title and its image,
// and this one draws neither. Said here, so the toolbar gives it the same square every other control in
// the title bar stands in.
- (NSSize)intrinsicContentSize {
    return NSMakeSize(kCCNToolbarItemHeight, kCCNToolbarItemHeight);
}

// The mask follows the button's own bounds. Taking it from the image left the avatar square whenever a
// new one arrived at a different size, because an image handed over later never laid the button out
// again and the radius stayed at whatever the one before it had needed.
//
// It is only ever put round a photograph. A symbol is drawn to be seen whole, and several of them are
// wider than they are tall, so a circle would take their ends off.
- (void)layout {
    [super layout];

    self.layer.masksToBounds = (self.symbolName.length == 0);
    self.layer.cornerRadius = NSHeight(self.bounds) / 2;

    self.pill.frame = self.bounds;
    self.pill.cornerRadius = NSHeight(self.bounds) / 2;

    // Placed by its mark rather than by the picture around it, which carries padding of its own.
    let symbol = self.symbolView.image;
    let ink = symbol.inkBounds;
    self.symbolView.frame = (symbol
                             ? NSMakeRect(NSMidX(self.bounds) - NSMidX(ink), NSMidY(self.bounds) - NSMidY(ink), symbol.size.width, symbol.size.height)
                             : NSZeroRect);
}

// MARK: - Following the pointer

- (void)updateTrackingAreas {
    [super updateTrackingAreas];

    if (self.tracker) {
        [self removeTrackingArea:self.tracker];
    }

    self.tracker = [[NSTrackingArea alloc] initWithRect:NSZeroRect
                                                options:(NSTrackingActiveInKeyWindow | NSTrackingMouseEnteredAndExited | NSTrackingInVisibleRect)
                                                  owner:self
                                               userInfo:nil];
    [self addTrackingArea:self.tracker];
}

- (void)mouseEntered:(NSEvent *)event {
    self.mouseHovered = YES;
    self.pill.hidden = NO;
}

- (void)mouseExited:(NSEvent *)event {
    self.mouseHovered = NO;
    self.pill.hidden = YES;
}

// MARK: - Custom Accessors

- (void)setSymbolName:(NSString *)symbolName {
    _symbolName = [symbolName copy];
    self.image = nil;
    self.symbolView.symbolName = symbolName;
    self.symbolView.hidden = (symbolName.length == 0);
    [self setNeedsLayout:YES];
    [self setNeedsDisplay:YES];
}

- (void)setImage:(NSImage *)image {
    [super setImage:image];

    if (image) {
        _symbolName = nil;
        self.symbolView.hidden = YES;
        [self setNeedsLayout:YES];
    }
}

// MARK: - NSView

// Nothing but the avatar, drawn the way the search button next to it is drawn: a mark on its own, and
// the same pill under it whilst the pointer rests there. Whether anybody is signed in is said by which
// symbol stands here, so it needs no ring around it to say it again.
// Only a photograph is left to draw here, which the button scales into the circle the layer masks it
// to. A symbol has its own view, above the surface that lies under both of them.
- (void)drawRect:(NSRect)dirtyRect {
    if (self.symbolName.length > 0) {
        return;
    }

    [super drawRect:dirtyRect];
}

@end
