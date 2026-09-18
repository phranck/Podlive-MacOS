//
//  Created by Frank Gregor on 15/03/2017.
//  Copyright © 2017 cocoa:naut. All rights reserved.
//

#import "CCNPlayerView.h"
#import "CCNSpectrumView.h"
#import "CCNPlayerView_Private.h"
#import "CCNChannel.h"
#import "CCNPlayerPlayPauseButton.h"
#import "CCNPlayerStopButton.h"
#import "CCNPlayerVolumeControl.h"
#import "CCNPlayerImageView.h"
#import "CCNPlayerTint.h"
#import "CCNScrollingLabel.h"
#import "CCNImageCache.h"

#import "NSColor+Podlive.h"
#import "NSFont+Podlive.h"
#import "NSImage+Podlive.h"
#import "NSImageView+Podlive.h"
#import "NSString+Podlive.h"
#import "NSTextField+Tools.h"
#import "NSUserDefaults+Podlive.h"
#import "NSView+Podlive.h"


// Dark enough to lift the bar clearly off the podcasts behind it, and tight enough to stay a shadow
// rather than spreading into a haze. The bar sits just above the grid, so it falls close.
static const CGFloat kShadowOpacity = 0.55;
static const CGFloat kShadowRadius  = 7.0;
static const CGFloat kShadowOffset  = 3.0;

// How firmly the colour of what is playing is laid over the frosted glass.
static const CGFloat kTintWashOpacity = 0.44;

// How tall the analyser stands, centred in the bar. Taller than the room between the title and the top
// edge it used to fill, and no longer tied to either, so the row of bars reads as a thing of its own.
static const CGFloat kSpectrumHeight = 30.0;


@interface CCNPlayerView ()
@property (nonatomic) NSView *contentContainer;
@property (nonatomic) NSImageView *coverart;
@property (nonatomic) CCNPlayerImageView *listenerIcon;
@property (nonatomic) CCNPlayerImageView *timeIcon;
@property (nonatomic) NSTextField *listenerTextField;
@property (nonatomic) CCNScrollingLabel *titleLabel;
@property (nonatomic) NSTextField *timeTextField;
@property (nonatomic) CCNPlayerPlayPauseButton *playPauseButton;
@property (nonatomic) CCNPlayerVolumeControl *volumeControl;
@property (nonatomic) NSView *tintWash;

// One of the two is in force at any moment: the title ends at the analyser whilst it is shown, and at
// the play button whilst it is not.
@property (nonatomic) NSLayoutConstraint *titleEndsAtSpectrum;
@property (nonatomic) NSLayoutConstraint *titleEndsAtButtons;
@end

/**
 An image view that stays a circle.

 The radius has to be set where the size is known to have settled, which is here. Set from the player's
 own -layout it was read whilst the artwork still measured nothing, came out as zero, and stayed there,
 because the bar around it was not laid out again afterwards.
 */
// Closer to the edge of the bar than anything else in it. A circle set the same distance in as a
// rectangle reads as sitting further in, because only its nearest point comes that close, so it takes
// a smaller gap to look like the same one.
static const CGFloat kPlayerCoverartMargin = 4.0;


@interface CCNRoundImageView : NSImageView
@end

@implementation CCNRoundImageView

- (void)setFrameSize:(NSSize)newSize {
    [super setFrameSize:newSize];

    self.layer.cornerRadius = newSize.height / 2;
}

- (void)layout {
    [super layout];

    self.layer.cornerRadius = NSHeight(self.bounds) / 2;

}

@end


@implementation CCNPlayerView

- (instancetype)init {
    self = [super init];
    if (!self) return nil;

    _channel = nil;

    self.translatesAutoresizingMaskIntoConstraints = NO;
    self.wantsLayer = YES;

    [self addContentContainer];
    [self addFrostedBackground];
    [self addTintWash];
    [self setupUI];
    [self setupConstraints];
    [self setupNotifications];

    return self;
}

// A layer cannot both clip its contents and cast a shadow, so the rounding lives on the container and
// the shadow on the bar around it. The bar's radius follows its own height rather than being set to a
// number, which keeps it a pill whatever height it is given.
- (void)layout {
    [super layout];

    let cornerRadius = NSHeight(self.bounds) / 2;
    self.contentContainer.layer.cornerRadius = cornerRadius;


    [self applyShadowForCornerRadius:cornerRadius];
}

// The bar floats over the grid, and a shadow is what says so.
//
// This belongs in -layout rather than in the initialiser: AppKit rebuilds the backing layer of a
// layer-backed view as it goes, and anything written to the layer before the view reaches a window is
// gone by the time it is drawn.
- (void)applyShadowForCornerRadius:(CGFloat)cornerRadius {
    self.layer.shadowColor = NSColor.shadowColor.CGColor;
    self.layer.shadowOpacity = kShadowOpacity;
    self.layer.shadowRadius = kShadowRadius;
    self.layer.shadowOffset = CGSizeMake(0, -kShadowOffset);

    // Naming the shape saves the shadow being traced from the layer's contents on every frame. The
    // path comes back retained and the layer takes its own reference, so this one is handed back.
    let shadowPath = CGPathCreateWithRoundedRect(self.bounds, cornerRadius, cornerRadius, NULL);
    self.layer.shadowPath = shadowPath;
    CGPathRelease(shadowPath);
}

// A layer cannot both clip its contents and cast a shadow, so everything the bar shows sits in a
// container that does the clipping whilst the bar itself carries the shadow.
- (void)addContentContainer {
    let contentContainer = NSView.new;
    contentContainer.translatesAutoresizingMaskIntoConstraints = NO;
    contentContainer.wantsLayer = YES;
    contentContainer.layer.masksToBounds = YES;
    self.contentContainer = contentContainer;
    [self addSubview:contentContainer];

    [NSLayoutConstraint activateConstraints:@[
        [contentContainer.topAnchor constraintEqualToAnchor:self.topAnchor],
        [contentContainer.leftAnchor constraintEqualToAnchor:self.leftAnchor],
        [contentContainer.rightAnchor constraintEqualToAnchor:self.rightAnchor],
        [contentContainer.bottomAnchor constraintEqualToAnchor:self.bottomAnchor],
    ]];
}

// Frosted glass over whatever is behind it inside the window, which is the grid, so the podcasts show
// through blurred as they pass under the player.
- (void)addFrostedBackground {
    let frostedBackground = NSView.frostedBackgroundView;
    [self.contentContainer addSubview:frostedBackground positioned:NSWindowBelow relativeTo:nil];

    [NSLayoutConstraint activateConstraints:@[
        [frostedBackground.topAnchor constraintEqualToAnchor:self.contentContainer.topAnchor],
        [frostedBackground.leftAnchor constraintEqualToAnchor:self.contentContainer.leftAnchor],
        [frostedBackground.rightAnchor constraintEqualToAnchor:self.contentContainer.rightAnchor],
        [frostedBackground.bottomAnchor constraintEqualToAnchor:self.contentContainer.bottomAnchor],
    ]];
}

// The colour of whatever is playing, laid over the frosted glass rather than in place of it, so the
// grid still shows through blurred underneath and the bar still reads as glass. Short of opaque for the
// same reason: at full strength the blur is gone and the bar becomes a painted stripe.
- (void)addTintWash {
    let tintWash = NSView.new;
    tintWash.translatesAutoresizingMaskIntoConstraints = NO;
    tintWash.wantsLayer = YES;
    self.tintWash = tintWash;
    [self.contentContainer addSubview:tintWash];

    [NSLayoutConstraint activateConstraints:@[
        [tintWash.topAnchor constraintEqualToAnchor:self.contentContainer.topAnchor],
        [tintWash.leftAnchor constraintEqualToAnchor:self.contentContainer.leftAnchor],
        [tintWash.rightAnchor constraintEqualToAnchor:self.contentContainer.rightAnchor],
        [tintWash.bottomAnchor constraintEqualToAnchor:self.contentContainer.bottomAnchor],
    ]];

    [self updateTintWash];
}

- (void)updateTintWash {
    let tint = CCNPlayerTint.sharedTint.color;

    self.tintWash.layer.backgroundColor = (tint
                                           ? [tint colorWithAlphaComponent:kTintWashOpacity].CGColor
                                           : NSColor.clearColor.CGColor);
}

- (void)setupUI {
    _coverart = CCNRoundImageView.new;
    _coverart.wantsLayer = YES;

    // The view's own property rather than the layer's masksToBounds. AppKit writes this onto the layer
    // on every display pass, so a layer told to clip directly is told not to again a moment later, and
    // the artwork comes out square inside a round corner.
    _coverart.clipsToBounds = YES;
    _coverart.translatesAutoresizingMaskIntoConstraints = NO;
    _coverart.imageScaling = NSImageScaleProportionallyUpOrDown;
    [self.contentContainer addSubview:_coverart];


    _listenerIcon = [CCNPlayerImageView viewWithSize:NSMakeSize(23.0, 23.0) imageType:CCNPlayerImageTypeListener];
    [self.contentContainer addSubview:_listenerIcon];


    _timeIcon = [CCNPlayerImageView viewWithSize:NSMakeSize(23.0, 23.0) imageType:CCNPlayerImageTypeTimer];
    [self.contentContainer addSubview:_timeIcon];


    _playPauseButton = [CCNPlayerPlayPauseButton buttonWithSize:NSMakeSize(32.0, 32.0) actionHandler:nil];
    _playPauseButton.borderWidth = 2.0;
    [self.contentContainer addSubview:_playPauseButton];

    _stopButton = [CCNPlayerStopButton buttonWithSize:NSMakeSize(32.0, 32.0) actionHandler:nil];
    _stopButton.borderWidth = 2.0;
    [self.contentContainer addSubview:_stopButton];

    _volumeControl = CCNPlayerVolumeControl.new;
    [self.contentContainer addSubview:_volumeControl];


    _titleLabel = CCNScrollingLabel.new;
    _titleLabel.font = [NSFont fontWithName:NSFont.podliveMediumFontName size:18.0];
    [self.contentContainer addSubview:_titleLabel];


    _spectrumView = CCNSpectrumView.new;
    _spectrumView.translatesAutoresizingMaskIntoConstraints = NO;
    _spectrumView.style = NSUserDefaults.standardUserDefaults.spectrumStyle;

    // Clicking the bars changes how they are drawn. There is nothing else in the bar to click there, and
    // a switch in the settings for something this small would be a setting nobody finds.
    _spectrumView.clickHandler = ^{
        let defaults = NSUserDefaults.standardUserDefaults;
        defaults.spectrumStyle = (defaults.spectrumStyle == CCNSpectrumStyleFromTheMiddle
                                  ? CCNSpectrumStyleFromTheFloor
                                  : CCNSpectrumStyleFromTheMiddle);
    };
    [self.contentContainer addSubview:_spectrumView];

    _listenerTextField = [self defaultTextField];
    _listenerTextField.font = [NSFont fontWithName:NSFont.podliveRegularFontName size:13.0];
    _listenerTextField.stringValue = @"";
    [_listenerTextField sizeToFit];
    [self.contentContainer addSubview:_listenerTextField];


    _timeTextField = [self defaultTextField];
    _timeTextField.font = [NSFont fontWithName:NSFont.podliveRegularFontName size:13.0];
    _timeTextField.stringValue = @"00:00:00";
    [_timeTextField sizeToFit];
    [self.contentContainer addSubview:_timeTextField];
}

- (void)setupNotifications {
    let nc = NSNotificationCenter.defaultCenter;
    [nc addObserver:self selector:@selector(handlePlayerDidStartPlayingNotification:)           name:CCNPlayerDidStartPlayingNotification object:nil];
    [nc addObserver:self selector:@selector(handlePlayerDidResumePlayingNotification:)          name:CCNPlayerDidResumePlayingNotification object:nil];
    [nc addObserver:self selector:@selector(handlePlayerDidPausePlayingNotification:)           name:CCNPlayerDidPausePlayingNotification object:nil];
    [nc addObserver:self selector:@selector(handlePlayerDidStopPlayingNotification:)            name:CCNPlayerDidStopPlayingNotification object:nil];
    [nc addObserver:self selector:@selector(handlePlayerDidChangedChannelNotification:)         name:CCNPlayerDidChangedChannelNotification object:nil];
    [nc addObserver:self selector:@selector(handlePushNotificationChannelListenerCountUpdated:) name:CCNPushNotificationChannelListenerCountUpdated object:nil];
    [nc addObserver:self selector:@selector(handleDidChangePlayerTintNotification:)            name:CCNDidChangePlayerTintNotification object:nil];
    [nc addObserver:self selector:@selector(handleDidChangeSpectrumStyleNotification:)          name:CCNDidChangeSpectrumStyleNotification object:nil];
}

- (void)setupConstraints {
    [NSLayoutConstraint activateConstraints:@[
        // Inset by the same amount on three sides, which leaves the round cover art concentric with
        // the rounded end of the bar and an even gap between the two.
        [self.coverart.topAnchor constraintEqualToAnchor:self.coverart.superview.topAnchor constant:kPlayerCoverartMargin],
        [self.coverart.bottomAnchor constraintEqualToAnchor:self.coverart.superview.bottomAnchor constant:-kPlayerCoverartMargin],
        [self.coverart.leftAnchor constraintEqualToAnchor:self.coverart.superview.leftAnchor constant:kPlayerCoverartMargin],
        [self.coverart.widthAnchor constraintEqualToAnchor:self.coverart.heightAnchor],

        [self.volumeControl.centerYAnchor constraintEqualToAnchor:self.stopButton.superview.centerYAnchor],
        [self.volumeControl.rightAnchor constraintEqualToAnchor:self.volumeControl.superview.rightAnchor constant:-kOuterEdgeMargin],
        [self.volumeControl.widthAnchor constraintEqualToConstant:NSWidth(self.volumeControl.frame)],
        [self.volumeControl.heightAnchor constraintEqualToConstant:NSHeight(self.volumeControl.frame)],

        [self.stopButton.centerYAnchor constraintEqualToAnchor:self.stopButton.superview.centerYAnchor],
        [self.stopButton.rightAnchor constraintEqualToAnchor:self.volumeControl.leftAnchor constant:-kInnerEdgeMargin],
        [self.stopButton.widthAnchor constraintEqualToConstant:self.stopButton.buttonSize.width],
        [self.stopButton.heightAnchor constraintEqualToAnchor:self.stopButton.widthAnchor],

        [self.playPauseButton.centerYAnchor constraintEqualToAnchor:self.playPauseButton.superview.centerYAnchor],
        [self.playPauseButton.rightAnchor constraintEqualToAnchor:self.stopButton.leftAnchor constant:-kInnerEdgeMargin],
        [self.playPauseButton.widthAnchor constraintEqualToConstant:self.playPauseButton.buttonSize.width],
        [self.playPauseButton.heightAnchor constraintEqualToAnchor:self.playPauseButton.widthAnchor],

        [self.titleLabel.leftAnchor constraintEqualToAnchor:self.coverart.rightAnchor constant:kOuterEdgeMargin/2],
        [self.titleLabel.bottomAnchor constraintEqualToAnchor:self.titleLabel.superview.bottomAnchor constant:-kOuterEdgeMargin/2],

        // Symbol and text meet on the line the capitals stand between, not on the middles of their
        // boxes: a text field's box holds room for descenders that "12:34" never uses, so centring the
        // boxes leaves the figures sitting low beside the symbol.
        [self.timeIcon.leftAnchor constraintEqualToAnchor:self.coverart.rightAnchor constant:kInnerEdgeDoubleMargin-4],
        [self.timeIcon.topAnchor constraintEqualToAnchor:self.timeIcon.superview.topAnchor constant:kOuterEdgeMargin/2],

        [self.timeTextField.leftAnchor constraintEqualToAnchor:self.timeIcon.rightAnchor constant:kInnerEdgeMargin/2],
        [self.timeTextField.firstBaselineAnchor constraintEqualToAnchor:self.timeIcon.centerYAnchor
                                                               constant:self.timeTextField.font.capHeight/2],

        [self.listenerIcon.centerYAnchor constraintEqualToAnchor:self.timeIcon.centerYAnchor],
        [self.listenerIcon.leftAnchor constraintEqualToAnchor:self.timeIcon.rightAnchor constant:kOuterEdgeMargin*4],

        [self.listenerTextField.leftAnchor constraintEqualToAnchor:self.listenerIcon.rightAnchor constant:kInnerEdgeMargin/2],
        [self.listenerTextField.firstBaselineAnchor constraintEqualToAnchor:self.listenerIcon.centerYAnchor
                                                                   constant:self.listenerTextField.font.capHeight/2],

        // The room left beside what is being counted, between it and the buttons, and in the middle of
        // the bar rather than in its upper half.
        [self.spectrumView.leftAnchor constraintEqualToAnchor:self.listenerTextField.rightAnchor constant:kOuterEdgeMargin],
        [self.spectrumView.rightAnchor constraintEqualToAnchor:self.playPauseButton.leftAnchor constant:-kOuterEdgeMargin],
        [self.spectrumView.centerYAnchor constraintEqualToAnchor:self.spectrumView.superview.centerYAnchor],
        [self.spectrumView.heightAnchor constraintEqualToConstant:kSpectrumHeight],
    ]];

    // Held apart from the rest, because which of the two is in force changes whilst the bar is standing.
    self.titleEndsAtSpectrum = [self.titleLabel.rightAnchor constraintEqualToAnchor:self.spectrumView.leftAnchor constant:-kInnerEdgeMargin];
    self.titleEndsAtButtons = [self.titleLabel.rightAnchor constraintEqualToAnchor:self.playPauseButton.leftAnchor constant:-kInnerEdgeMargin];

    [self setSpectrumVisible:!self.spectrumView.isHidden];
}

/**
 Shows or hides the analyser, and gives the title the room that leaves.

 @param visible Whether the analyser is being shown.
 */
- (void)setSpectrumVisible:(BOOL)visible {
    self.spectrumView.hidden = !visible;

    self.titleEndsAtSpectrum.active = visible;
    self.titleEndsAtButtons.active = !visible;
}

// MARK: - Notifications

- (void)handlePlayerDidStartPlayingNotification:(NSNotification *)note {
    self.playPauseButton.state = NSControlStateValueOn;
}

- (void)handlePlayerDidResumePlayingNotification:(NSNotification *)note {
    self.playPauseButton.state = NSControlStateValueOn;
}

- (void)handlePlayerDidPausePlayingNotification:(NSNotification *)note {
    self.playPauseButton.state = NSControlStateValueOff;

    // Nothing is measured whilst the sound is held, so the bars are cleared rather than left standing
    // at whatever the last moment of the broadcast happened to be.
    self.spectrumView.bands = @[];
}

- (void)handlePlayerDidStopPlayingNotification:(NSNotification *)note {
    self.playPauseButton.state = NSControlStateValueOff;
    self.spectrumView.bands = @[];
}

- (void)handlePlayerDidChangedChannelNotification:(NSNotification *)note {
    CCNChannel *playingChannel = note.userInfo[kUserInfoPlayingChannelKey];
    CCNChannel *replacedChannel = note.userInfo[kUserInfoReplacedChannelKey];
    if ([playingChannel isEqual:self.channel]) {
        self.playPauseButton.state = NSControlStateValueOff;
    }
    else if([replacedChannel isEqual:self.channel]) {
        self.playPauseButton.state = NSControlStateValueOn;
    }
}

// Everything in the bar draws from one place, so telling that place to draw again is the whole of it.
// The two controls that hold colours of their own are told as well, because neither is redrawn by the
// bar being redrawn.
- (void)handleDidChangeSpectrumStyleNotification:(NSNotification *)note {
    self.spectrumView.style = NSUserDefaults.standardUserDefaults.spectrumStyle;
}

- (void)handleDidChangePlayerTintNotification:(NSNotification *)note {
    [self updateTintWash];

    [self setNeedsDisplay:YES];
    [self.volumeControl setNeedsDisplay:YES];
}

// MARK: - Push Notifications

// Written whenever the podcast on the bar is the one the count is about. Held against what the channel
// says it would never be written at all: the manager puts the new figure into the channel before it
// says so, which is what lets everything else ask the channel rather than read it out of the message.
- (void)handlePushNotificationChannelListenerCountUpdated:(NSNotification *)note {
    let userInfo      = note.userInfo;
    let listenerCount = [userInfo[kUserInfoListenerCountKey] integerValue];
    let channelId     = (NSString *)userInfo[kUserInfoChannelIdKey];

    if (![self.channel.channelId isEqualToString:channelId]) {
        return;
    }

    [self.listenerTextField setStringValue:[self listenerCountTextForCount:listenerCount] animated:YES];
}

// MARK: - Helper

- (NSTextField *)defaultTextField {
    return NSTextField.podliveLabel;
}

- (NSString *)listenerCountTextForCount:(NSInteger)listenerCount {
    let formatString = (listenerCount == 1 ? [NSString listenerCountSingularFormatString] : [NSString listenerCountPluralFormatString]);
    return [NSString stringWithFormat:formatString, listenerCount];
}

// MARK: - Custom Accessors

- (void)setChannel:(CCNChannel *)channel {
    _channel = channel;

    self.timeTextField.stringValue = @"00:00:00";
    [self.titleLabel setStringValue:(self.channel.name ?: @"") animated:YES];

    @weakify(self);
    [NSImage loadFromURL:self.channel.coverartThumbnail200URL
        placeholderImage:NSImage.channelPlaceholder
         prefetchHandler:^(NSImage *cachedImage) {
             @strongify(self);
             if (cachedImage) {
                 [self.coverart crossfadeToImage:cachedImage completion:nil];
                 [CCNPlayerTint.sharedTint takeColorFromCover:cachedImage];
             }
         }
         fetchCompletion:^(NSImage *fetchedImage, BOOL isCached) {
             @strongify(self);
             [self.coverart crossfadeToImage:fetchedImage completion:nil];
             [CCNPlayerTint.sharedTint takeColorFromCover:fetchedImage];
         }];

    [self.channel.parseObject fetchInBackgroundWithBlock:^(PFObject *object, NSError *error) {
        if (!error) {
            @strongify(self);
            self.channel.listenerCount = [object[CCNChannelFieldListenerCount] integerValue];
            [self.listenerTextField setStringValue:[self listenerCountTextForCount:self.channel.listenerCount] animated:YES];
        }
    }];
}

// Everything in the bar takes the one foreground colour, which follows the appearance and the colour
// the bar is tinted in, and therefore has to be reapplied whenever the bar is redrawn.
- (void)drawRect:(NSRect)dirtyRect {
    let tint = CCNPlayerTint.sharedTint;
    let foregroundColor = tint.foregroundColor;
    let hoverColor = tint.hoverForegroundColor;

    self.timeIcon.tintColor                 = foregroundColor;
    self.listenerIcon.tintColor             = foregroundColor;

    self.titleLabel.textColor               = foregroundColor;
    self.listenerTextField.textColor        = foregroundColor;
    self.timeTextField.textColor            = foregroundColor;

    self.playPauseButton.tintColor          = foregroundColor;
    self.playPauseButton.tintHighlightColor = hoverColor;

    self.stopButton.tintColor               = foregroundColor;
    self.stopButton.tintHighlightColor      = hoverColor;

    self.spectrumView.tintColor             = foregroundColor;
}

@end
