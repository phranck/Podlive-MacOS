//
//  Created by Frank Gregor on 15/03/2017.
//  Copyright © 2017 cocoa:naut. All rights reserved.
//

#import "LWPlayerViewController.h"
#import "LWSpectrumView.h"
#import "LWPlayerView.h"
#import "LWPlayerView_Private.h"
#import "LWPlayer.h"
#import "LWPlayerPlayPauseButton.h"
#import "LWPlayerStopButton.h"
#import "LWPlayerVolumeControl.h"
#import "LWChannel.h"

#import "NSAppearance+Podlive.h"
#import "NSSlider+Podlive.h"
#import "NSString+Tools.h"
#import "NSUserDefaults+Podlive.h"


@interface LWPlayerViewController () <LWPlayerDelegate>
@property (nullable, nonatomic, strong) id spectrumWatcherToken;
@property (nonatomic, readonly) LWPlayerView *contentView;
@property (nonatomic, strong) LWPlayer *player;
@property (nonatomic, strong) NSArray *notificationObservers;
@end

@implementation LWPlayerViewController

- (void)loadView {
    self.view = LWPlayerView.new;
}

- (void)dealloc {
    // One watcher fewer, and with nobody watching at all nothing is measured.
    if (self.spectrumWatcherToken) {
        [self.player removeSpectrumWatcher:self.spectrumWatcherToken];
        self.spectrumWatcherToken = nil;
    }

    let nc = NSNotificationCenter.defaultCenter;
    [nc removeObserver:self];

    // Block observers are keyed by their token rather than by the observing object, so the call
    // above leaves them registered.
    for (id observer in self.notificationObservers) {
        [nc removeObserver:observer];
    }
}

- (void)viewDidLoad {
    self.player = LWPlayer.sharedInstance;

    [self setupUI];
    [self setupNotifications];
    [self takeUpWhateverIsPlaying];

    [super viewDidLoad];
}

- (void)viewWillAppear {
    [super viewWillAppear];

}

- (void)setupUI {
    let defaults = NSUserDefaults.standardUserDefaults;
    self.player.delegate = self;
    [self installSpectrumHandler];

    @weakify(self);

    self.contentView.playPauseButton.actionHandler = ^(__kindof LWBaseButton *actionButton) {
        @strongify(self);
        [self.player togglePlayback];
    };


    self.contentView.stopButton.actionHandler = ^(__kindof LWBaseButton *actionButton) {
        @strongify(self);
        [self.player stop];
    };


    // A player already playing keeps the level it is at, because a bar built whilst a podcast is running
    // is a window being opened rather than a podcast being started. Only a player with nothing on takes
    // the stored level.
    if (!self.player.currentChannel) {
        self.player.volume = defaults.playerVolume;
    }

    self.contentView.volumeControl.slider.floatValue = self.player.volume;
    self.contentView.volumeControl.slider.actionHandler = ^(LWPlayerVolumeSlider *slider) {
        @strongify(self);
        self.player.volume = slider.floatValue;

        switch (defaults.volumeLevelPersistenceBehaviour) {
            case LWPlayerVolumeLevelPersistenceBehaviourGlobal:
                defaults.playerVolume = slider.floatValue;
                break;
            case LWPlayerVolumeLevelPersistenceBehaviourPerChannel:
                [defaults setPlayerVolume:slider.floatValue forChannelId:self.contentView.channel.channelId];
                break;
        }
    };
}

// What is playing is asked for rather than waited for. A bar built after a podcast was started from the
// menu bar hears nothing about it, because the notification that puts a podcast on the bar was sent
// before this controller existed.
- (void)takeUpWhateverIsPlaying {
    let channel = self.player.currentChannel;
    if (!channel) {
        return;
    }

    self.contentView.channel = channel;

    let sounding = (self.player.status == LWPlayerStatusPlaying || self.player.status == LWPlayerStatusWaiting);
    self.contentView.playPauseButton.state = (sounding ? NSControlStateValueOn : NSControlStateValueOff);
}

- (void)setupNotifications {
    let notificationCenter = NSNotificationCenter.defaultCenter;
    let mainQueue          = NSOperationQueue.mainQueue;

    @weakify(self);
    let notificationHandler = ^(NSNotification *note) {
        @strongify(self);

        let newChannel = (LWChannel *)note.userInfo[kUserInfoPlayingChannelKey];
        let defaults   = NSUserDefaults.standardUserDefaults;

        switch (defaults.volumeLevelPersistenceBehaviour) {
            case LWPlayerVolumeLevelPersistenceBehaviourGlobal: {
                self.contentView.channel = newChannel;
                break;
            }
            case LWPlayerVolumeLevelPersistenceBehaviourPerChannel: {
                let previousChannel = self.contentView.channel;

                self.contentView.channel = newChannel;

                let newPlayerVolume = [defaults playerVolumeForChannelId:newChannel.channelId];
                let previousPlayerVolume = (previousChannel ? [defaults playerVolumeForChannelId:previousChannel.channelId] : kDefaultPlayerVolume);
                self.player.volume = previousPlayerVolume;
                self.contentView.volumeControl.slider.floatValue = previousPlayerVolume;


                [NSAnimationContext runAnimationGroup:^(NSAnimationContext *context) {
                    context.duration = 0.42;
                    context.timingFunction = [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseOut];

                    self.player.volume = newPlayerVolume;
                    self.contentView.volumeControl.slider.animator.floatValue = newPlayerVolume;

                } completionHandler:nil];
                break;
            }
        }
    };

    let spectrumSettingHandler = ^(NSNotification *note) {
        @strongify(self);
        [self installSpectrumHandler];
    };

    self.notificationObservers = @[
        [notificationCenter addObserverForName:LWPlayerDidStartPlayingNotification object:nil queue:mainQueue usingBlock:notificationHandler],
        [notificationCenter addObserverForName:LWPlayerDidChangedChannelNotification object:nil queue:mainQueue usingBlock:notificationHandler],
        [notificationCenter addObserverForName:LWDidChangeSpectrumSettingNotification object:nil queue:mainQueue usingBlock:spectrumSettingHandler],
    ];
}

// MARK: - Custom Accessors

- (LWPlayerView *)contentView {
    return (LWPlayerView *)self.view;
}

// The bars are fed only whilst this controller exists, which is whilst something is playing, and only
// whilst somebody wants to see them. The handler is what switches the analysis on, so a strip nobody has
// asked for costs nothing at all rather than being measured and then hidden.
- (void)installSpectrumHandler {
    if (self.spectrumWatcherToken) {
        [self.player removeSpectrumWatcher:self.spectrumWatcherToken];
        self.spectrumWatcherToken = nil;
    }

    if (!NSUserDefaults.standardUserDefaults.showsSpectrumAnalyzer) {
        [self.contentView setSpectrumVisible:NO];
        self.contentView.spectrumView.bands = @[];
        return;
    }

    [self.contentView setSpectrumVisible:YES];

    @weakify(self);
    self.spectrumWatcherToken = [self.player addSpectrumWatcher:^(NSArray<NSNumber *> *bands) {
        @strongify(self);
        self.contentView.spectrumView.bands = bands;
    }];
}

// MARK: - LWPlayerDelegate

- (void)playerCurrentPlayingTime:(NSTimeInterval)playingTime {
    self.contentView.timeTextField.stringValue = [NSString stringFromTimeInterval:playingTime];
}

// Nothing arrives any more, which for a live stream is the end of it. The player goes away rather than
// sitting there with a clock that has stopped.
- (void)playerDidFailWithError:(nullable NSError *)error {
    LWLogError(@"the stream stopped arriving: %@", error.localizedDescription);

    [self.player stop];
}

@end
