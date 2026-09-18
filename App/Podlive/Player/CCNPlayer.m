//
//  Created by Frank Gregor on 24/03/2017.
//  Copyright © 2017 cocoa:naut. All rights reserved.
//

#import <MediaPlayer/MediaPlayer.h>

#import "CCNPlayer.h"
#import "CCNAudioStream.h"
#import "CCNChannel.h"

const CGFloat kCCNPlayerViewHeight = 73.0;

// How often the playing time is reported. Twice a second is often enough that a clock counting seconds
// never looks stuck, and seldom enough to be free.
static const NSTimeInterval kPlayingTimeInterval = 0.5;

@interface CCNPlayer ()
@property (nonatomic, strong) NSMutableDictionary<NSUUID *, void (^)(NSArray<NSNumber *> *)> *spectrumWatchers;
@property (nonatomic, strong) CCNAudioStream *stream;
@property (nonatomic, strong) CCNChannel *currentChannel;
@property (nonatomic, strong) NSTimer *playingTimeTimer;
@property (nonatomic, strong) NSDate *startedPlayingAt;
@property (nonatomic, assign) CCNPlayerStatus status;
@end

@implementation CCNPlayer

CCN_SINGLETON(sharedInstance)

- (instancetype)initSingleton {
    self = [super init];
    if (!self) return nil;

    _status = CCNPlayerStatusUndefined;
    _volume = 1.0;
    _spectrumWatchers = NSMutableDictionary.new;

    return self;
}

// MARK: - Setup

// The stream URL comes from the backend and can be absent, so the channel is turned away before
// anything is built from it.
- (BOOL)canPlayChannel:(CCNChannel *)channel {
    if (channel.streamURL) {
        return YES;
    }

    CCNLogError(@"channel '%@' carries no stream URL", channel.name);
    [NSNotificationCenter.defaultCenter postNotificationName:CCNPlayerErrorPlayingNotification
                                                      object:nil
                                                    userInfo:@{ kUserInfoPlayingChannelKey: channel }];
    return NO;
}

- (void)setupPlayerWithChannel:(nonnull CCNChannel *)channel {
    if (![self canPlayChannel:channel]) {
        return;
    }

    let notificationCenter = NSNotificationCenter.defaultCenter;

    switch (self.status) {
        case CCNPlayerStatusUndefined:
        case CCNPlayerStatusEnded: {
            [self startChannel:channel];
            break;
        }

        case CCNPlayerStatusPaused: {
            if (![self.currentChannel isEqual:channel]) {
                [self startChannel:channel];
                break;
            }

            [self resume];
            break;
        }

        default: {
            if ([self.currentChannel isEqual:channel]) {
                [self pause];
                break;
            }

            // Another channel whilst one is playing: the one that was on says so before the new one
            // starts, because the grid follows both.
            [notificationCenter postNotificationName:CCNPlayerDidChangedChannelNotification
                                              object:nil
                                            userInfo:@{ kUserInfoReplacedChannelKey: self.currentChannel,
                                                        kUserInfoPlayingChannelKey: channel }];
            [self startChannel:channel];
            break;
        }
    }
}

// MARK: - Audio Control

- (void)play {
    if (!self.currentChannel) {
        CCNLogError(@"Before playing, please set a channel using 'setupPlayerWithChannel:'");
        return;
    }

    [self startChannel:self.currentChannel];
}

- (void)resume {
    if (!self.currentChannel) {
        CCNLogError(@"Before playing, please set a channel using 'setupPlayerWithChannel:'");
        return;
    }

    // Opened afresh, because a live stream carried on without us. What comes back is the broadcast as
    // it stands now, not the moment it was left at.
    [self startChannel:self.currentChannel];

    [NSNotificationCenter.defaultCenter postNotificationName:CCNPlayerDidResumePlayingNotification
                                                      object:nil
                                                    userInfo:@{ kUserInfoPlayingChannelKey: self.currentChannel }];
}

// There is no holding a live stream, so this closes the connection and keeps the channel. What it is
// not is a mute: a connection that stays open goes on using the line and goes on counting as a listener
// for a broadcast nobody is listening to. -resume opens it again, wherever the broadcast has got to.
- (void)pause {
    if (!self.currentChannel) {
        CCNLogInfo(@"Nothing to pause. The player isn't playing.");
        return;
    }

    [self.stream stop];
    self.stream = nil;
    [self stopPlayingTimeTimer];
    self.status = CCNPlayerStatusPaused;

    [NSNotificationCenter.defaultCenter postNotificationName:CCNPlayerDidPausePlayingNotification
                                                      object:nil
                                                    userInfo:@{ kUserInfoPlayingChannelKey: self.currentChannel }];
}

- (void)stop {
    if (!self.currentChannel) {
        CCNLogInfo(@"Nothing to stop. The player isn't playing.");
        return;
    }

    let channel = self.currentChannel;

    [self.stream stop];
    self.stream = nil;
    [self stopPlayingTimeTimer];
    self.status = CCNPlayerStatusUndefined;
    self.currentChannel = nil;

    [NSNotificationCenter.defaultCenter postNotificationName:CCNPlayerDidStopPlayingNotification
                                                      object:nil
                                                    userInfo:@{ kUserInfoPlayingChannelKey: channel }];
}

- (void)togglePlayback {
    switch (self.status) {
        case CCNPlayerStatusPaused:
        case CCNPlayerStatusEnded:
            [self resume];
            break;

        case CCNPlayerStatusPlaying:
        case CCNPlayerStatusWaiting:
            [self pause];
            break;

        case CCNPlayerStatusUndefined:
            break;
    }
}

// MARK: - Custom Accessors

- (void)setVolume:(float)volume {
    _volume = volume;
    self.stream.volume = _volume;
}

// MARK: - Watching the spectrum

- (id)addSpectrumWatcher:(void (^)(NSArray<NSNumber *> *))handler {
    let token = NSUUID.UUID;
    self.spectrumWatchers[token] = [handler copy];
    [self updateStreamSpectrumHandler];

    return token;
}

- (void)removeSpectrumWatcher:(id)token {
    [self.spectrumWatchers removeObjectForKey:token];
    [self updateStreamSpectrumHandler];
}

// The stream measures whilst it has a handler and not otherwise, so what decides whether anything is
// measured at all is whether anybody has asked to watch.
- (void)updateStreamSpectrumHandler {
    if (self.spectrumWatchers.count == 0) {
        self.stream.spectrumHandler = nil;
        return;
    }

    @weakify(self);
    self.stream.spectrumHandler = ^(NSArray<NSNumber *> *bands) {
        @strongify(self);
        for (void (^theWatcher)(NSArray<NSNumber *> *) in self.spectrumWatchers.allValues) {
            theWatcher(bands);
        }
    };
}

// MARK: - Private

- (void)startChannel:(CCNChannel *)channel {
    [self.stream stop];

    self.currentChannel = channel;
    self.status = CCNPlayerStatusWaiting;

    let stream = [[CCNAudioStream alloc] initWithURL:channel.streamURL];
    stream.volume = self.volume;

    @weakify(self);
    stream.statusHandler = ^(CCNAudioStreamStatus status, NSError *error) {
        @strongify(self);
        [self streamDidReportStatus:status error:error];
    };

    self.stream = stream;

    // After it is the player's own, because what is handed to it watches through this object.
    [self updateStreamSpectrumHandler];

    [stream play];

    [self startPlayingTimeTimer];

    [NSNotificationCenter.defaultCenter postNotificationName:CCNPlayerDidStartPlayingNotification
                                                      object:nil
                                                    userInfo:@{ kUserInfoPlayingChannelKey: channel }];
}

// The stream reports what it is doing; the player turns that into what the rest of the app watches.
- (void)streamDidReportStatus:(CCNAudioStreamStatus)status error:(NSError *)error {
    switch (status) {
        case CCNAudioStreamStatusBuffering:
            self.status = CCNPlayerStatusWaiting;
            break;

        case CCNAudioStreamStatusPlaying:
            self.status = CCNPlayerStatusPlaying;
            break;

        case CCNAudioStreamStatusIdle:
            // Whoever closed the stream has already said what that means for the player: holding it
            // leaves the channel in place, stopping it takes everything down. Neither is undone here.
            break;

        case CCNAudioStreamStatusFailed: {
            self.status = CCNPlayerStatusEnded;
            [self stopPlayingTimeTimer];

            if ([self.delegate respondsToSelector:@selector(playerDidFailWithError:)]) {
                [self.delegate playerDidFailWithError:error];
            }

            if (self.currentChannel) {
                [NSNotificationCenter.defaultCenter postNotificationName:CCNPlayerErrorPlayingNotification
                                                                  object:nil
                                                                userInfo:@{ kUserInfoPlayingChannelKey: self.currentChannel }];
            }
            break;
        }
    }
}

// What is counted is how long this channel has been on, not how far into a recording anybody is: a
// live stream has no position to report.
- (void)startPlayingTimeTimer {
    [self stopPlayingTimeTimer];

    self.startedPlayingAt = NSDate.date;

    @weakify(self);
    self.playingTimeTimer = [NSTimer scheduledTimerWithTimeInterval:kPlayingTimeInterval repeats:YES block:^(NSTimer *timer) {
        @strongify(self);
        [self.delegate playerCurrentPlayingTime:[NSDate.date timeIntervalSinceDate:self.startedPlayingAt]];
    }];
}

- (void)stopPlayingTimeTimer {
    [self.playingTimeTimer invalidate];
    self.playingTimeTimer = nil;
}

@end
