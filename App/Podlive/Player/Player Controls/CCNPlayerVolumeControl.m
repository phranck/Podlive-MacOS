//
//  Created by Frank Gregor on 04/04/2017.
//  Copyright © 2017 cocoa:naut. All rights reserved.
//

#import "CCNPlayerVolumeControl.h"
#import "NSColor+Podlive.h"
#import "NSImage+Tools.h"
#import "NSView+Podlive.h"

static const CGFloat kCCNPlayerVolumeSliderIconEdgeLength = 18.0;

@interface CCNPlayerVolumeControl ()
@property (nonatomic, strong) NSImageView *volumeLowIcon;
@property (nonatomic, strong) NSImageView *volumeHighIcon;
@property (nonatomic, strong) NSImage *volumeLowSourceImage;
@property (nonatomic, strong) NSImage *volumeHighSourceImage;
@property (nonatomic, strong) id volumeSliderObserver;
@end

@implementation CCNPlayerVolumeControl

- (instancetype)init {
    self = [super init];
    if (!self) return nil;

    self.translatesAutoresizingMaskIntoConstraints = NO;
    self.wantsLayer = YES;
    self.frame = NSMakeRect(0, 0, 110.0, kCCNPlayerVolumeSliderIconEdgeLength+2);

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
    _volumeLowSourceImage  = [self sourceImageNamed:@"player-volume-low"];
    _volumeHighSourceImage = [self sourceImageNamed:@"player-volume-high"];

    _volumeLowIcon = [NSImageView imageViewWithImage:[_volumeLowSourceImage imageTintedWithColor:NSColor.lightGrayColor]];
    _volumeLowIcon.translatesAutoresizingMaskIntoConstraints = NO;
    _volumeLowIcon.wantsLayer = YES;
    _volumeLowIcon.backgroundColor = [NSColor clearColor];
    [self addSubview:_volumeLowIcon];

    _volumeHighIcon = [NSImageView imageViewWithImage:[_volumeHighSourceImage imageTintedWithColor:NSColor.lightGrayColor]];
    _volumeHighIcon.translatesAutoresizingMaskIntoConstraints = NO;
    _volumeHighIcon.wantsLayer = YES;
    _volumeHighIcon.backgroundColor = [NSColor clearColor];
    [self addSubview:_volumeHighIcon];

    _slider = CCNPlayerVolumeSlider.new;
    _slider.controlSize = NSControlSizeSmall;
    [self addSubview:_slider];
}

// +imageNamed: hands out a shared instance, so resizing it would change the image for every other
// user of that asset.
- (NSImage *)sourceImageNamed:(NSString *)imageName {
    NSImage *sourceImage = [[NSImage imageNamed:imageName] copy];
    sourceImage.size = NSMakeSize(kCCNPlayerVolumeSliderIconEdgeLength, kCCNPlayerVolumeSliderIconEdgeLength);
    return sourceImage;
}

// Both the slider notification and -drawRect: need the icons in the tint that matches the current
// volume. Tinting what is already on screen would stack one tint on the next, so both start from the
// untinted source image.
- (void)updateIconTintForVolume:(float)volume {
    self.volumeLowIcon.image  = [self.volumeLowSourceImage imageTintedWithColor:[NSColor.playerTextColor colorWithAlphaComponent:1 - volume]];
    self.volumeHighIcon.image = [self.volumeHighSourceImage imageTintedWithColor:[NSColor.playerTextColor colorWithAlphaComponent:volume]];
}

- (void)setupNotifications {
    let nc = NSNotificationCenter.defaultCenter;
    let mainQueue = NSOperationQueue.mainQueue;

    @weakify(self);
    self.volumeSliderObserver = [nc addObserverForName:CCNPlayerVolumeSliderActionNotification object:nil queue:mainQueue usingBlock:^(NSNotification *note) {
        @strongify(self);
        let slider = (CCNPlayerVolumeSlider *)note.object;
        [self updateIconTintForVolume:slider.floatValue];
    }];
}

// MARK: - Auto Layout

- (void)updateConstraints {
    [NSLayoutConstraint activateConstraints:@[
        [self.volumeLowIcon.centerYAnchor constraintEqualToAnchor:self.volumeLowIcon.superview.centerYAnchor],
        [self.volumeLowIcon.leftAnchor constraintEqualToAnchor:self.volumeLowIcon.superview.leftAnchor],
        [self.volumeLowIcon.widthAnchor constraintEqualToConstant:self.volumeLowIcon.image.size.width],
        [self.volumeLowIcon.heightAnchor constraintEqualToAnchor:self.volumeLowIcon.widthAnchor],

        [self.volumeHighIcon.centerYAnchor constraintEqualToAnchor:self.volumeHighIcon.superview.centerYAnchor],
        [self.volumeHighIcon.rightAnchor constraintEqualToAnchor:self.volumeHighIcon.superview.rightAnchor],
        [self.volumeHighIcon.widthAnchor constraintEqualToConstant:self.volumeHighIcon.image.size.width],
        [self.volumeHighIcon.heightAnchor constraintEqualToAnchor:self.volumeHighIcon.widthAnchor],

        [self.slider.topAnchor constraintEqualToAnchor:self.slider.superview.topAnchor],
        [self.slider.bottomAnchor constraintEqualToAnchor:self.slider.superview.bottomAnchor],
        [self.slider.leftAnchor constraintEqualToAnchor:self.volumeLowIcon.rightAnchor constant:kInnerEdgeMargin/2],
        [self.slider.rightAnchor constraintEqualToAnchor:self.volumeHighIcon.leftAnchor constant:-kInnerEdgeMargin/2],
    ]];

    [super updateConstraints];
}

- (void)drawRect:(NSRect)dirtyRect {
    [super drawRect:dirtyRect];

    self.slider.minimumTrackTintColor = NSColor.playerButtonBorderColor;
    self.slider.maximumTrackTintColor = NSColor.playerButtonHighlightColor;

    [self updateIconTintForVolume:self.slider.floatValue];
}

@end
