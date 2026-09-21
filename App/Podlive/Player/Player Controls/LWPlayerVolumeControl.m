//
//  Created by Frank Gregor on 04/04/2017.
//  Copyright © 2017 cocoa:naut. All rights reserved.
//

#import "LWPlayerVolumeControl.h"
#import "LWPlayerTint.h"
#import "NSColor+Podlive.h"
#import "NSImage+Podlive.h"
#import "NSView+Podlive.h"

// The drawn height of the mark, rather than its point size. The three wave symbols draw different
// amounts of ink at the same point size, so asking for a height is what stops the icon changing size
// as the level crosses a threshold.
static const CGFloat kLWPlayerVolumeIconInkHeight = 14.0;

// Wide enough for the widest of the four symbols. Measured rather than chosen: at a 14 point ink
// height the images are 16, 19, 22 and 23 points wide, so anything narrower clips the third wave.
static const CGFloat kLWPlayerVolumeIconWidth = 24.0;

// The slider keeps the 66 points it had; what the second icon and its gap took goes to the analyser.
static const CGFloat kLWPlayerVolumeSliderWidth = 66.0;
static const CGFloat kLWPlayerVolumeControlHeight = 20.0;

/**
 The symbol that says this much volume.

 Silence gets a speaker with no waves, because a wave drawn where nothing can be heard says the
 opposite of what is true. The rest of the range is split evenly across the three wave symbols.
 */
static NSString *LWVolumeSymbolName(float volume) {
    if (volume <= 0.0f)      return @"speaker.fill";
    if (volume <= 1.0f / 3)  return @"speaker.wave.1.fill";
    if (volume <= 2.0f / 3)  return @"speaker.wave.2.fill";

    return @"speaker.wave.3.fill";
}

@interface LWPlayerVolumeControl ()
@property (nonatomic, strong) NSImageView *volumeIcon;
// What the icon currently draws. Building a symbol measures its ink over up to three rasterisations,
// and this runs on every step of a drag, so the image is rebuilt when the symbol or the tint actually
// changes and not on every notification.
@property (nonatomic, copy) NSString *shownSymbolName;
@property (nonatomic, strong) NSColor *shownColor;
@property (nonatomic, strong) id volumeSliderObserver;
@end

@implementation LWPlayerVolumeControl

- (instancetype)init {
    self = [super init];
    if (!self) return nil;

    self.translatesAutoresizingMaskIntoConstraints = NO;
    self.wantsLayer = YES;
    // Worked out here rather than as a constant, because kInnerEdgeMargin lives in another
    // translation unit and is therefore not available to a static initialiser. Repeating its value
    // would be a second place to change it.
    let width = kLWPlayerVolumeSliderWidth + kInnerEdgeMargin/2 + kLWPlayerVolumeIconWidth;
    self.frame = NSMakeRect(0, 0, width, kLWPlayerVolumeControlHeight);

    [self setupUI];
    [self setupNotifications];

    return self;
}

- (void)dealloc {
    if (self.volumeSliderObserver) {
        [NSNotificationCenter.defaultCenter removeObserver:self.volumeSliderObserver];
    }
}

- (void)setupUI {
    _volumeIcon = NSImageView.new;
    _volumeIcon.translatesAutoresizingMaskIntoConstraints = NO;
    _volumeIcon.imageScaling = NSImageScaleNone;
    // Every one of the four symbols starts its ink 2 points in, so aligning the image left keeps the
    // speaker cone at one place and lets the waves grow into the space on its right. Centred, the
    // cone would jog sideways each time the level crossed a threshold.
    _volumeIcon.imageAlignment = NSImageAlignLeft;
    [self addSubview:_volumeIcon];

    _slider = LWPlayerVolumeSlider.new;
    _slider.controlSize = NSControlSizeSmall;
    [self addSubview:_slider];
}

// The icon says the level through which symbol it is, and never through its colour. Somebody dragging
// the slider is already being told the level by the knob, and a colour changing under the pointer at
// the same time reads as the control reacting rather than as the level being shown.
- (void)updateIconForVolume:(float)volume {
    let symbolName = LWVolumeSymbolName(volume);
    let color = LWPlayerTint.sharedTint.foregroundColor;

    if ([symbolName isEqualToString:self.shownSymbolName] && [color isEqual:self.shownColor]) {
        return;
    }

    self.volumeIcon.image = [NSImage hierarchicalSymbolNamed:symbolName
                                                   inkHeight:kLWPlayerVolumeIconInkHeight
                                                       color:color
                                                 description:NSLocalizedString(@"Volume", @"")];
    self.shownSymbolName = symbolName;
    self.shownColor = color;
}

- (void)setupNotifications {
    let nc = NSNotificationCenter.defaultCenter;
    let mainQueue = NSOperationQueue.mainQueue;

    @weakify(self);
    self.volumeSliderObserver = [nc addObserverForName:LWPlayerVolumeSliderActionNotification object:nil queue:mainQueue usingBlock:^(NSNotification *note) {
        @strongify(self);
        let slider = (LWPlayerVolumeSlider *)note.object;
        [self updateIconForVolume:slider.floatValue];
    }];
}

// MARK: - Auto Layout

- (void)updateConstraints {
    [NSLayoutConstraint activateConstraints:@[
        [self.volumeIcon.centerYAnchor constraintEqualToAnchor:self.volumeIcon.superview.centerYAnchor],
        [self.volumeIcon.rightAnchor constraintEqualToAnchor:self.volumeIcon.superview.rightAnchor],
        [self.volumeIcon.widthAnchor constraintEqualToConstant:kLWPlayerVolumeIconWidth],
        [self.volumeIcon.heightAnchor constraintEqualToConstant:kLWPlayerVolumeControlHeight],

        [self.slider.centerYAnchor constraintEqualToAnchor:self.slider.superview.centerYAnchor],
        [self.slider.leftAnchor constraintEqualToAnchor:self.slider.superview.leftAnchor],
        [self.slider.rightAnchor constraintEqualToAnchor:self.volumeIcon.leftAnchor constant:-kInnerEdgeMargin/2],
    ]];

    [super updateConstraints];
}

- (void)drawRect:(NSRect)dirtyRect {
    [super drawRect:dirtyRect];

    // The tint follows the cover art, so the colour the icon is built in can change without the volume
    // having moved. Asking here keeps the two in step without a second observer.
    [self updateIconForVolume:self.slider.floatValue];
}

@end
