//
//  Created by Frank Gregor on 04/04/2017.
//  Copyright © 2017 cocoa:naut. All rights reserved.
//

#import "LWPlayerVolumeControl.h"
#import "LWPlayerTint.h"
#import "NSColor+Podlive.h"
#import "NSImage+Podlive.h"
#import "NSView+Podlive.h"

// A point size rather than a drawn height, which is the difference between the four symbols sharing
// one speaker and each being scaled to its own.
//
// The three waves do not all reach the same height: at one point size the first three symbols draw 14
// points of ink and the third wave draws 16. Asking for a fixed ink height therefore shrinks that one
// symbol, speaker and all, by about eight percent, and the speaker jumps on the last step alone. At a
// fixed point size every symbol draws the same speaker, starting its ink 2 points in and 1 point up,
// and only the waves are added beside it.
static const CGFloat kLWPlayerVolumeIconPointSize = 16.0;

// Measured at that point size rather than chosen: the images are 15, 18, 21 and 24 points wide and up
// to 18 tall, so anything smaller clips the third wave.
static const CGFloat kLWPlayerVolumeIconWidth = 24.0;
static const CGFloat kLWPlayerVolumeIconHeight = 18.0;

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
// What the icon currently draws. Building a symbol costs a rasterisation, and this runs on every step
// of a drag, so the image is rebuilt when the symbol or the tint actually changes rather than on every
// notification.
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

    // Worked out here rather than as a constant, because kInnerEdgeMargin lives in another translation
    // unit and is therefore not available to a static initialiser. Repeating its value would be a
    // second place to change it.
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
    // Every symbol starts its ink 2 points in and 1 point up, so pinning the image to the bottom left
    // puts the speaker at one place whatever symbol is showing. Centred, which is the default, the
    // taller third-wave image would shift it both sideways and down.
    _volumeIcon.imageAlignment = NSImageAlignBottomLeft;
    [self addSubview:_volumeIcon];

    _slider = LWPlayerVolumeSlider.new;
    _slider.controlSize = NSControlSizeSmall;

    // Without this the filled track is tinted or not at the system's discretion: the header says
    // trackFillColor applies "in appearances that support it", and the automatic prominence decides
    // per appearance. Asking for it outright is what makes the colour arrive on macOS 26 and 27 as
    // well. Below that the property does not exist and the colour was always taken.
    if (@available(macOS 26.0, *)) {
        _slider.tintProminence = NSTintProminencePrimary;
    }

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
                                                   pointSize:kLWPlayerVolumeIconPointSize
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
        [self.volumeIcon.heightAnchor constraintEqualToConstant:kLWPlayerVolumeIconHeight],

        [self.slider.centerYAnchor constraintEqualToAnchor:self.slider.superview.centerYAnchor],
        [self.slider.leftAnchor constraintEqualToAnchor:self.slider.superview.leftAnchor],
        [self.slider.rightAnchor constraintEqualToAnchor:self.volumeIcon.leftAnchor constant:-kInnerEdgeMargin/2],
    ]];

    [super updateConstraints];
}

- (void)drawRect:(NSRect)dirtyRect {
    [super drawRect:dirtyRect];

    // The tint follows the cover art, so both the icon's colour and the filled part of the track can
    // change without the volume having moved. Asking here keeps them in step without a second observer.
    let tint = LWPlayerTint.sharedTint;

    self.slider.trackFillColor = tint.foregroundColor;

    [self updateIconForVolume:self.slider.floatValue];
}

@end
