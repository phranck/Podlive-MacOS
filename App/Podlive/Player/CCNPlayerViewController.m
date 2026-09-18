//
//  Created by Frank Gregor on 15/03/2017.
//  Copyright © 2017 cocoa:naut. All rights reserved.
//

#import "CCNPlayerViewController.h"
#import "CCNSpectrumView.h"
#import "CCNPlayerView.h"
#import "CCNPlayerView_Private.h"
#import "CCNPlayer.h"
#import "CCNPlayerPlayPauseButton.h"
#import "CCNPlayerStopButton.h"
#import "CCNPlayerVolumeControl.h"
#import "CCNChannel.h"

#import "NSAppearance+Podlive.h"
#import "NSSlider+Podlive.h"
#import "NSString+Tools.h"
#import "NSUserDefaults+Podlive.h"


@interface CCNPlayerViewController () <CCNPlayerDelegate>
@property (nullable, nonatomic, strong) id spectrumWatcherToken;
@property (nonatomic, readonly) CCNPlayerView *contentView;
@property (nonatomic, strong) CCNPlayer *player;
@property (nonatomic, strong) NSArray *notificationObservers;
@end

@implementation CCNPlayerViewController

- (void)loadView {
    self.view = CCNPlayerView.new;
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
    self.player = CCNPlayer.sharedInstance;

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

    self.contentView.playPauseButton.actionHandler = ^(__kindof CCNBaseButton *actionButton) {
        @strongify(self);
        [self.player togglePlayback];
    };


    self.contentView.stopButton.actionHandler = ^(__kindof CCNBaseButton *actionButton) {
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
    self.contentView.volumeControl.slider.actionHandler = ^(CCNPlayerVolumeSlider *slider) {
        @strongify(self);
        self.player.volume = slider.floatValue;

        switch (defaults.volumeLevelPersistenceBehaviour) {
            case CCNPlayerVolumeLevelPersistenceBehaviourGlobal:
                defaults.playerVolume = slider.floatValue;
                break;
            case CCNPlayerVolumeLevelPersistenceBehaviourPerChannel:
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

    let sounding = (self.player.status == CCNPlayerStatusPlaying || self.player.status == CCNPlayerStatusWaiting);
    self.contentView.playPauseButton.state = (sounding ? NSControlStateValueOn : NSControlStateValueOff);
}

- (void)setupNotifications {
    let notificationCenter = NSNotificationCenter.defaultCenter;
    let mainQueue          = NSOperationQueue.mainQueue;

    @weakify(self);
    let notificationHandler = ^(NSNotification *note) {
        @strongify(self);

        let newChannel = (CCNChannel *)note.userInfo[kUserInfoPlayingChannelKey];
        let defaults   = NSUserDefaults.standardUserDefaults;

        switch (defaults.volumeLevelPersistenceBehaviour) {
            case CCNPlayerVolumeLevelPersistenceBehaviourGlobal: {
                self.contentView.channel = newChannel;
                break;
            }
            case CCNPlayerVolumeLevelPersistenceBehaviourPerChannel: {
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
        [notificationCenter addObserverForName:CCNPlayerDidStartPlayingNotification object:nil queue:mainQueue usingBlock:notificationHandler],
        [notificationCenter addObserverForName:CCNPlayerDidChangedChannelNotification object:nil queue:mainQueue usingBlock:notificationHandler],
        [notificationCenter addObserverForName:CCNDidChangeSpectrumSettingNotification object:nil queue:mainQueue usingBlock:spectrumSettingHandler],
    ];
}

// MARK: - Custom Accessors

- (CCNPlayerView *)contentView {
    return (CCNPlayerView *)self.view;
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

// MARK: - CCNPlayerDelegate

- (void)playerCurrentPlayingTime:(NSTimeInterval)playingTime {
    self.contentView.timeTextField.stringValue = [NSString stringFromTimeInterval:playingTime];
}

// Nothing arrives any more, which for a live stream is the end of it. The player goes away rather than
// sitting there with a clock that has stopped.
- (void)playerDidFailWithError:(nullable NSError *)error {
    CCNLogError(@"the stream stopped arriving: %@", error.localizedDescription);

    [self.player stop];
}

@end
