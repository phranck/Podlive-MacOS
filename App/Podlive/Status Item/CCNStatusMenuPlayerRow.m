//
//  Created by Frank Gregor on 18/09/2026.
//  Copyright © 2026 cocoa:naut. All rights reserved.
//

#import "CCNStatusMenuPlayerRow.h"
#import "CCNStatusMenuCard.h"

#import "CCNChannel.h"
#import "CCNPlayerPlayPauseButton.h"
#import "CCNPlayerTint.h"
#import "CCNPlayerStopButton.h"
#import "CCNSpectrumView.h"

#import "NSImage+Podlive.h"
#import "NSImageView+Podlive.h"
#import "NSUserDefaults+Podlive.h"

// Stated as a macro, because the cover is worked out from it and a constant cannot be built from
// another constant in C.
#define kPlayerRowHeight 40.0

const CGFloat kCCNStatusMenuPlayerRowHeight = kPlayerRowHeight;

// The cover is as tall as the row, because the row is the mini player and the cover is what it is of.
static const CGFloat kCoverEdgeLength = kPlayerRowHeight;

// The two controls, at the size a symbol still reads at in a menu.
static const CGFloat kControlEdgeLength = 26.0;

// What stands between the cover, the sound and the controls.
static const CGFloat kRowSpacing = 10.0;

// How thick a single bar is drawn here. The strip spans everything between the cover and the controls,
// and the bars are a comb across it rather than a row of blocks. The room each one is given comes to
// about ten points, so this leaves a little under half of it as the gap.
static const CGFloat kSpectrumBarWidth = 6.0;

// How far the analyser is held off the top and the bottom of the row, so the bars read as a strip
// inside it rather than as something filling it.
static const CGFloat kSpectrumInset = 6.0;


@interface CCNStatusMenuPlayerRow ()
@property (nonatomic, strong) CCNChannel *channel;
@property (nonatomic, strong) NSImageView *coverView;
@property (nonatomic, strong) CCNSpectrumView *spectrumView;
@property (nonatomic, strong) CCNPlayerPlayPauseButton *playPauseButton;
@property (nonatomic, strong) CCNPlayerStopButton *stopButton;
@property (nullable, nonatomic, strong) id spectrumWatcherToken;
@end

@implementation CCNStatusMenuPlayerRow

+ (instancetype)rowForChannel:(CCNChannel *)channel {
    CCNStatusMenuPlayerRow *row = CCNStatusMenuPlayerRow.new;
    row.channel = channel;
    [row setupUI];
    [row setupNotifications];
    [row watchTheSpectrum];
    [row updatePlayPauseState];

    return row;
}

- (instancetype)init {
    self = [super initWithFrame:NSZeroRect];
    if (!self) return nil;

    self.translatesAutoresizingMaskIntoConstraints = NO;
    self.wantsLayer = YES;

    return self;
}

- (void)dealloc {
    [NSNotificationCenter.defaultCenter removeObserver:self];

    if (self.spectrumWatcherToken) {
        [CCNPlayer.sharedInstance removeSpectrumWatcher:self.spectrumWatcherToken];
    }
}

// MARK: - Setup

- (void)setupUI {
    let coverView = NSImageView.podliveRoundedImageView;
    [coverView setImageFromURL:self.channel.coverartThumbnail200URL
                   placeholder:NSImage.channelPlaceholder
                      animated:NO];

    // The cover stands in the card's own corner, one card padding in on three sides, so its curve is the
    // card's own less that distance. That is what holds the gap between the two curves the same the
    // whole way round, and at this size it comes out as the rounded square it looks like rather than as
    // a rectangle with the corners taken off.
    coverView.layer.cornerRadius = kCCNStatusMenuInnerCornerRadius;

    self.coverView = coverView;
    [self addSubview:coverView];

    // The same colour the player bar in the window draws in, so the two show the same podcast in the
    // same colour. Untinted, the panel keeps its own, because the bar's colours are made for the dark
    // glass it sits on and not for a card.
    let tint = CCNPlayerTint.sharedTint;
    let mark = (tint.color ? tint.foregroundColor : NSColor.secondaryLabelColor);
    let markHighlight = (tint.color ? tint.hoverForegroundColor : NSColor.labelColor);

    let spectrumView = CCNSpectrumView.new;
    spectrumView.translatesAutoresizingMaskIntoConstraints = NO;
    spectrumView.barWidth = kSpectrumBarWidth;
    spectrumView.style = NSUserDefaults.standardUserDefaults.spectrumStyle;

    // The same colour the rest of the mini player is drawn in, so the setting that decides whether the
    // player's own colour is carried by what stands on it decides this too. Tinted, that colour comes
    // already lifted to a brightness that stands on the card, which wears the very same colour as a wash.
    spectrumView.tintColor = (tint.color ? tint.foregroundColor : NSColor.controlTextColor);
    self.spectrumView = spectrumView;
    [self addSubview:spectrumView];

    let playPauseButton = [CCNPlayerPlayPauseButton buttonWithSize:NSMakeSize(kControlEdgeLength, kControlEdgeLength)
                                                     actionHandler:^(__kindof CCNBaseButton *button) {
        [CCNPlayer.sharedInstance togglePlayback];
    }];
    playPauseButton.tintColor = mark;
    playPauseButton.tintHighlightColor = markHighlight;
    self.playPauseButton = playPauseButton;
    [self addSubview:playPauseButton];

    let stopButton = [CCNPlayerStopButton buttonWithSize:NSMakeSize(kControlEdgeLength, kControlEdgeLength)
                                           actionHandler:^(__kindof CCNBaseButton *button) {
        [CCNPlayer.sharedInstance stop];
    }];
    stopButton.tintColor = mark;
    stopButton.tintHighlightColor = markHighlight;
    self.stopButton = stopButton;
    [self addSubview:stopButton];

    [NSLayoutConstraint activateConstraints:@[
        [coverView.leadingAnchor constraintEqualToAnchor:self.leadingAnchor],
        [coverView.centerYAnchor constraintEqualToAnchor:self.centerYAnchor],
        [coverView.widthAnchor constraintEqualToConstant:kCoverEdgeLength],
        [coverView.heightAnchor constraintEqualToConstant:kCoverEdgeLength],

        [stopButton.trailingAnchor constraintEqualToAnchor:self.trailingAnchor],
        [stopButton.centerYAnchor constraintEqualToAnchor:self.centerYAnchor],
        [stopButton.widthAnchor constraintEqualToConstant:kControlEdgeLength],
        [stopButton.heightAnchor constraintEqualToConstant:kControlEdgeLength],

        [playPauseButton.trailingAnchor constraintEqualToAnchor:stopButton.leadingAnchor constant:-kRowSpacing / 2],
        [playPauseButton.centerYAnchor constraintEqualToAnchor:self.centerYAnchor],
        [playPauseButton.widthAnchor constraintEqualToConstant:kControlEdgeLength],
        [playPauseButton.heightAnchor constraintEqualToConstant:kControlEdgeLength],

        [spectrumView.leadingAnchor constraintEqualToAnchor:coverView.trailingAnchor constant:kRowSpacing],
        [spectrumView.trailingAnchor constraintEqualToAnchor:playPauseButton.leadingAnchor constant:-kRowSpacing],
        [spectrumView.topAnchor constraintEqualToAnchor:self.topAnchor constant:kSpectrumInset],
        [spectrumView.bottomAnchor constraintEqualToAnchor:self.bottomAnchor constant:-kSpectrumInset],
    ]];
}

// Every one of these changes what the play button reads, and none of them changes anything else here.
- (void)setupNotifications {
    let notificationCenter = NSNotificationCenter.defaultCenter;
    for (NSString *theName in @[ CCNPlayerDidStartPlayingNotification,
                                 CCNPlayerDidResumePlayingNotification,
                                 CCNPlayerDidPausePlayingNotification,
                                 CCNPlayerDidStopPlayingNotification ]) {
        [notificationCenter addObserver:self selector:@selector(updatePlayPauseState) name:theName object:nil];
    }
}

// The same setting the player bar follows, because it is the same analyser and one of them showing bars
// whilst the other is switched off would read as a fault.
- (void)watchTheSpectrum {
    if (!NSUserDefaults.standardUserDefaults.showsSpectrumAnalyzer) {
        self.spectrumView.hidden = YES;
        return;
    }

    @weakify(self);
    self.spectrumWatcherToken = [CCNPlayer.sharedInstance addSpectrumWatcher:^(NSArray<NSNumber *> *bands) {
        @strongify(self);
        self.spectrumView.bands = bands;
    }];
}

// MARK: - Notifications

- (void)updatePlayPauseState {
    let player = CCNPlayer.sharedInstance;
    let sounding = (player.status == CCNPlayerStatusPlaying || player.status == CCNPlayerStatusWaiting);

    self.playPauseButton.state = (sounding ? NSControlStateValueOn : NSControlStateValueOff);

    if (!sounding) {
        self.spectrumView.bands = @[];
    }
}

@end
