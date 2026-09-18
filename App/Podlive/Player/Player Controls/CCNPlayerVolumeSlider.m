//
//  Created by Frank Gregor on 04/04/2017.
//  Copyright © 2017 cocoa:naut. All rights reserved.
//

#import "CCNPlayerVolumeSlider.h"
#import "NSColor+Podlive.h"

NSString *const CCNPlayerVolumeSliderActionNotification = @"CCNPlayerVolumeSliderActionNotification";

@interface CCNPlayerVolumeSliderCell : NSSliderCell
@property (nonatomic, strong) NSColor *trackColor;
@property (nonatomic, strong) NSColor *filledTrackColor;
@end


@implementation CCNPlayerVolumeSlider

+ (void)initialize {
    [CCNPlayerVolumeSlider setCellClass:[CCNPlayerVolumeSliderCell class]];
}

+ (Class)cellClass {
    return [CCNPlayerVolumeSliderCell class];
}

- (instancetype)init {
    self = [super init];
    if (!self) return nil;

    self.translatesAutoresizingMaskIntoConstraints = NO;
    self.wantsLayer = YES;

    return self;
}

// MARK: - Custom Accessors

- (void)setActionHandler:(CCNPlayerVolumeSliderAction)actionHandler {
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
    [(CCNPlayerVolumeSliderCell *)self.cell setTrackColor:trackColor];

    [self setNeedsDisplay:YES];
}

- (NSColor *)trackColor {
    return [(CCNPlayerVolumeSliderCell *)self.cell trackColor];
}

- (void)setFilledTrackColor:(NSColor *)filledTrackColor {
    [(CCNPlayerVolumeSliderCell *)self.cell setFilledTrackColor:filledTrackColor];

    [self setNeedsDisplay:YES];
}

- (NSColor *)filledTrackColor {
    return [(CCNPlayerVolumeSliderCell *)self.cell filledTrackColor];
}

// MARK: - Actions

- (void)handleSliderAction:(CCNPlayerVolumeSlider *)button {
    if (self.actionHandler) {
        @weakify(self);
        dispatch_async(dispatch_get_main_queue(), ^{
            @strongify(self);
            self.actionHandler(self);
            [NSNotificationCenter.defaultCenter postNotificationName:CCNPlayerVolumeSliderActionNotification object:self];
        });
    }
}

@end



@implementation CCNPlayerVolumeSliderCell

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
