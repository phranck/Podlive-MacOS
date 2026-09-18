//
//  Created by Frank Gregor on 04/04/2017.
//  Copyright © 2017 cocoa:naut. All rights reserved.
//

#import "LWPlayerVolumeSlider.h"
#import "NSColor+Podlive.h"

NSString *const LWPlayerVolumeSliderActionNotification = @"LWPlayerVolumeSliderActionNotification";

@interface LWPlayerVolumeSliderCell : NSSliderCell
@property (nonatomic, strong) NSColor *trackColor;
@property (nonatomic, strong) NSColor *filledTrackColor;
@end


@implementation LWPlayerVolumeSlider

+ (void)initialize {
    [LWPlayerVolumeSlider setCellClass:[LWPlayerVolumeSliderCell class]];
}

+ (Class)cellClass {
    return [LWPlayerVolumeSliderCell class];
}

- (instancetype)init {
    self = [super init];
    if (!self) return nil;

    self.translatesAutoresizingMaskIntoConstraints = NO;
    self.wantsLayer = YES;

    return self;
}

// MARK: - Custom Accessors

- (void)setActionHandler:(LWPlayerVolumeSliderAction)actionHandler {
    if (actionHandler) {
        _actionHandler = [actionHandler copy];
        self.target = self;
        self.action = @selector(handleSliderAction:);
    }
    else {
        _actionHandler = nil;
        self.target = nil;
        self.action = nil;
    }
}

// The cell holds the colour and the slider is what draws, so one without the other leaves the groove in
// whatever colour it had when it was last drawn.
- (void)setTrackColor:(NSColor *)trackColor {
    [(LWPlayerVolumeSliderCell *)self.cell setTrackColor:trackColor];

    [self setNeedsDisplay:YES];
}

- (NSColor *)trackColor {
    return [(LWPlayerVolumeSliderCell *)self.cell trackColor];
}

- (void)setFilledTrackColor:(NSColor *)filledTrackColor {
    [(LWPlayerVolumeSliderCell *)self.cell setFilledTrackColor:filledTrackColor];

    [self setNeedsDisplay:YES];
}

- (NSColor *)filledTrackColor {
    return [(LWPlayerVolumeSliderCell *)self.cell filledTrackColor];
}

// MARK: - Actions

- (void)handleSliderAction:(LWPlayerVolumeSlider *)button {
    if (self.actionHandler) {
        @weakify(self);
        dispatch_async(dispatch_get_main_queue(), ^{
            @strongify(self);
            self.actionHandler(self);
            [NSNotificationCenter.defaultCenter postNotificationName:LWPlayerVolumeSliderActionNotification object:self];
        });
    }
}

@end



@implementation LWPlayerVolumeSliderCell

- (instancetype)init {
    self = [super init];
    if (!self) return nil;

    // The same two colours the control reapplies on every redraw, so a cell drawn before that has
    // happened cannot show a different pair.
    self.trackColor = NSColor.playerTrackColor;
    self.filledTrackColor = NSColor.playerForegroundColor;

    return self;
}

static const CGFloat kTrackHeight = 5.0;

// The whole groove is drawn first and the part up to the knob over it, so the level shows as the bright
// stretch on a dimmed track.
- (void)drawBarInside:(NSRect)rect flipped:(BOOL)flipped {
    rect.size.height = kTrackHeight;

    let trackRadius = rect.size.height / 2;
    let level = (self.doubleValue - self.minValue) / (self.maxValue - self.minValue);

    var filledRect = rect;
    filledRect.size.width = level * NSWidth(rect);

    let trackPath = [NSBezierPath bezierPathWithRoundedRect:rect xRadius:trackRadius yRadius:trackRadius];
    [self.trackColor setFill];
    [trackPath fill];

    let filledPath = [NSBezierPath bezierPathWithRoundedRect:filledRect xRadius:trackRadius yRadius:trackRadius];
    [self.filledTrackColor setFill];
    [filledPath fill];
}

@end
