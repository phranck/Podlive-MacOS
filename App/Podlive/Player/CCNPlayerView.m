//
//  Created by Frank Gregor on 15/03/2017.
//  Copyright © 2017 cocoa:naut. All rights reserved.
//

#import "CCNPlayerView.h"
#import "CCNPlayerView_Private.h"
#import "CCNChannel.h"
#import "CCNPlayerPlayPauseButton.h"
#import "CCNPlayerStopButton.h"
#import "CCNPlayerVolumeControl.h"
#import "CCNPlayerImageView.h"
#import "CCNImageCache.h"

#import "NSColor+Podlive.h"
#import "NSFont+Podlive.h"
#import "NSImage+Podlive.h"
#import "NSImageView+Podlive.h"
#import "NSString+Podlive.h"
#import "NSTextField+Tools.h"
#import "NSView+Podlive.h"


@interface CCNPlayerView ()
@property (nonatomic) NSImageView *coverart;
@property (nonatomic) CCNPlayerImageView *listenerIcon;
@property (nonatomic) CCNPlayerImageView *timeIcon;
@property (nonatomic) NSTextField *listenerTextField;
@property (nonatomic) NSTextField *titleTextField;
@property (nonatomic) NSTextField *timeTextField;
@property (nonatomic) CCNPlayerPlayPauseButton *playPauseButton;
@property (nonatomic) CCNPlayerVolumeControl *volumeControl;
@end

@implementation CCNPlayerView

- (instancetype)init {
    self = [super init];
    if (!self) return nil;

    _channel = nil;

    self.translatesAutoresizingMaskIntoConstraints = NO;
    self.wantsLayer = YES;

    // The bar floats clear of the window edges, so it is rounded off and everything inside it, the
    // frosting included, is clipped to that shape.
    self.layer.masksToBounds = YES;

    [self addFrostedBackground];
    [self setupUI];
    [self setupConstraints];
    [self setupNotifications];

    return self;
}

// The radius follows the height rather than being set to a number, so the bar stays a pill whatever
// height it is given.
- (void)layout {
    [super layout];

    self.layer.cornerRadius = NSHeight(self.bounds) / 2;
    self.coverart.layer.cornerRadius = NSHeight(self.coverart.bounds) / 2;
}

// Frosted glass over whatever is behind it inside the window, which is the grid, so the podcasts show
// through blurred as they pass under the player.
//
// The frosting stays on whilst the window is not the active one, because a player that is still going
// should not look switched off.
- (void)addFrostedBackground {
    let frostedBackground = NSVisualEffectView.new;
    frostedBackground.translatesAutoresizingMaskIntoConstraints = NO;
    frostedBackground.material = NSVisualEffectMaterialHUDWindow;
    frostedBackground.blendingMode = NSVisualEffectBlendingModeWithinWindow;
    frostedBackground.state = NSVisualEffectStateActive;
    [self addSubview:frostedBackground positioned:NSWindowBelow relativeTo:nil];

    [NSLayoutConstraint activateConstraints:@[
        [frostedBackground.topAnchor constraintEqualToAnchor:self.topAnchor],
        [frostedBackground.leftAnchor constraintEqualToAnchor:self.leftAnchor],
        [frostedBackground.rightAnchor constraintEqualToAnchor:self.rightAnchor],
        [frostedBackground.bottomAnchor constraintEqualToAnchor:self.bottomAnchor],
    ]];
}

- (void)setupUI {
    _coverart = NSImageView.new;
    _coverart.wantsLayer = YES;
    _coverart.layer.masksToBounds = YES;
    _coverart.translatesAutoresizingMaskIntoConstraints = NO;
    _coverart.imageScaling = NSImageScaleProportionallyUpOrDown;
    [self addSubview:_coverart];


    _listenerIcon = [CCNPlayerImageView viewWithSize:NSMakeSize(23.0, 23.0) imageType:CCNPlayerImageTypeListener];
    [self addSubview:_listenerIcon];


    _timeIcon = [CCNPlayerImageView viewWithSize:NSMakeSize(23.0, 23.0) imageType:CCNPlayerImageTypeTimer];
    [self addSubview:_timeIcon];


    _playPauseButton = [CCNPlayerPlayPauseButton buttonWithSize:NSMakeSize(32.0, 32.0) actionHandler:nil];
    _playPauseButton.borderWidth = 2.0;
   [self addSubview:_playPauseButton];

    _stopButton = [CCNPlayerStopButton buttonWithSize:NSMakeSize(32.0, 32.0) actionHandler:nil];
    _stopButton.borderWidth = 2.0;
    [self addSubview:_stopButton];

    _volumeControl = CCNPlayerVolumeControl.new;
    [self addSubview:_volumeControl];


    _titleTextField = [self defaultTextField];
    _titleTextField.font = [NSFont fontWithName:NSFont.podliveMediumFontName size:18.0];
    _titleTextField.cell.wraps = YES;
    _titleTextField.cell.lineBreakMode = NSLineBreakByTruncatingTail;
    [self addSubview:_titleTextField];


    _listenerTextField = [self defaultTextField];
    _listenerTextField.font = [NSFont fontWithName:NSFont.podliveRegularFontName size:13.0];
    _listenerTextField.stringValue = @"";
    [_listenerTextField sizeToFit];
    [self addSubview:_listenerTextField];


    _timeTextField = [self defaultTextField];
    _timeTextField.font = [NSFont fontWithName:NSFont.podliveRegularFontName size:13.0];
    _timeTextField.stringValue = @"00:00:00";
    [_timeTextField sizeToFit];
    [self addSubview:_timeTextField];
}

- (void)setupNotifications {
    let nc = NSNotificationCenter.defaultCenter;
    [nc addObserver:self selector:@selector(handlePlayerDidStartPlayingNotification:)           name:CCNPlayerDidStartPlayingNotification object:nil];
    [nc addObserver:self selector:@selector(handlePlayerDidResumePlayingNotification:)          name:CCNPlayerDidResumePlayingNotification object:nil];
    [nc addObserver:self selector:@selector(handlePlayerDidPausePlayingNotification:)           name:CCNPlayerDidPausePlayingNotification object:nil];
    [nc addObserver:self selector:@selector(handlePlayerDidStopPlayingNotification:)            name:CCNPlayerDidStopPlayingNotification object:nil];
    [nc addObserver:self selector:@selector(handlePlayerDidChangedChannelNotification:)         name:CCNPlayerDidChangedChannelNotification object:nil];
    [nc addObserver:self selector:@selector(handlePushNotificationChannelListenerCountUpdated:) name:CCNPushNotificationChannelListenerCountUpdated object:nil];
}

- (void)setupConstraints {
    [NSLayoutConstraint activateConstraints:@[
        // Inset by the same amount on three sides, which leaves the round cover art concentric with
        // the rounded end of the bar and an even gap between the two.
        [self.coverart.topAnchor constraintEqualToAnchor:self.coverart.superview.topAnchor constant:kInnerEdgeMargin],
        [self.coverart.bottomAnchor constraintEqualToAnchor:self.coverart.superview.bottomAnchor constant:-kInnerEdgeMargin],
        [self.coverart.leftAnchor constraintEqualToAnchor:self.coverart.superview.leftAnchor constant:kInnerEdgeMargin],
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

        [self.titleTextField.leftAnchor constraintEqualToAnchor:self.coverart.rightAnchor constant:kOuterEdgeMargin/2],
        [self.titleTextField.rightAnchor constraintEqualToAnchor:self.playPauseButton.leftAnchor constant:-kInnerEdgeMargin],
        [self.titleTextField.bottomAnchor constraintEqualToAnchor:self.titleTextField.superview.bottomAnchor constant:-kOuterEdgeMargin/2],

        [self.timeIcon.leftAnchor constraintEqualToAnchor:self.coverart.rightAnchor constant:kInnerEdgeDoubleMargin-4],
        [self.timeIcon.topAnchor constraintEqualToAnchor:self.timeIcon.superview.topAnchor constant:kOuterEdgeMargin/2],

        [self.timeTextField.leftAnchor constraintEqualToAnchor:self.timeIcon.rightAnchor constant:kInnerEdgeMargin/2],
        [self.timeTextField.centerYAnchor constraintEqualToAnchor:self.timeIcon.centerYAnchor constant:-2.0],

        [self.listenerIcon.centerYAnchor constraintEqualToAnchor:self.timeIcon.centerYAnchor],
        [self.listenerIcon.leftAnchor constraintEqualToAnchor:self.timeIcon.rightAnchor constant:kOuterEdgeMargin*4],

        [self.listenerTextField.leftAnchor constraintEqualToAnchor:self.listenerIcon.rightAnchor constant:kInnerEdgeMargin/2],
        [self.listenerTextField.centerYAnchor constraintEqualToAnchor:self.timeTextField.centerYAnchor],
    ]];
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
}

- (void)handlePlayerDidStopPlayingNotification:(NSNotification *)note {
    self.playPauseButton.state = NSControlStateValueOff;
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

// MARK: - Push Notifications

- (void)handlePushNotificationChannelListenerCountUpdated:(NSNotification *)note {
    let userInfo      = note.userInfo;
    let listenerCount = [userInfo[kUserInfoListenerCountKey] integerValue];
    let channelId     = (NSString *)userInfo[kUserInfoChannelIdKey];

    if ([self.channel.channelId isEqualToString:channelId] && self.channel.listenerCount != listenerCount) {
        [self.listenerTextField setStringValue:[self listenerCountTextForCount:listenerCount] animated:YES];
    }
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
    [self.titleTextField setStringValue:self.channel.name animated:YES];

    @weakify(self);
    [NSImage loadFromURL:self.channel.coverartThumbnail200URL
        placeholderImage:NSImage.channelPlaceholder
         prefetchHandler:^(NSImage *cachedImage) {
             @strongify(self);
             if (cachedImage) {
                 [self.coverart crossfadeToImage:cachedImage completion:nil];
             }
         }
         fetchCompletion:^(NSImage *fetchedImage, BOOL isCached) {
             @strongify(self);
             [self.coverart crossfadeToImage:fetchedImage completion:nil];
         }];

    [self.channel.parseObject fetchInBackgroundWithBlock:^(PFObject *object, NSError *error) {
        if (!error) {
            @strongify(self);
            self.channel.listenerCount = [object[CCNChannelFieldListenerCount] integerValue];
            [self.listenerTextField setStringValue:[self listenerCountTextForCount:self.channel.listenerCount] animated:YES];
        }
    }];
}

// Everything in the bar takes the one foreground colour, which follows the appearance and therefore
// has to be reapplied whenever the bar is redrawn.
- (void)drawRect:(NSRect)dirtyRect {
    let foregroundColor = NSColor.playerForegroundColor;

    self.timeIcon.tintColor                 = foregroundColor;
    self.listenerIcon.tintColor             = foregroundColor;

    self.titleTextField.textColor           = foregroundColor;
    self.listenerTextField.textColor        = foregroundColor;
    self.timeTextField.textColor            = foregroundColor;

    self.playPauseButton.tintColor          = foregroundColor;
    self.playPauseButton.tintHighlightColor = NSColor.playerForegroundHoverColor;

    self.stopButton.tintColor               = foregroundColor;
    self.stopButton.tintHighlightColor      = NSColor.playerForegroundHoverColor;
}

@end
