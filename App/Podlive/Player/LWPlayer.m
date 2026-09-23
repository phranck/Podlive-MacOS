//
//  Created by Frank Gregor on 24/03/2017.
//  Copyright © 2017 LAYERED. All rights reserved.
//

#import <MediaPlayer/MediaPlayer.h>

#import "LWPlayer.h"
#import "LWAirPlayOutput.h"
#import "LWAirPlayReceiver.h"
#import "LWAudioStream.h"
#import "LWChannel.h"

#import "NSApplication+Tools.h"

const CGFloat kLWPlayerViewHeight = 73.0;

// How often the playing time is reported. Twice a second is often enough that a clock counting seconds
// never looks stuck, and seldom enough to be free.
static const NSTimeInterval kPlayingTimeInterval = 0.5;

@interface LWPlayer ()
@property (nonatomic, strong) NSMutableDictionary<NSUUID *, void (^)(NSArray<NSNumber *> *)> *spectrumWatchers;
@property (nonatomic, strong) LWAudioStream *stream;
@property (nonatomic, strong, nullable) LWAirPlayOutput *airPlayOutput;
@property (nonatomic, strong, nullable) LWAirPlayReceiver *airPlayReceiver;
@property (nonatomic, strong) LWChannel *currentChannel;
@property (nonatomic, strong) NSTimer *playingTimeTimer;
@property (nonatomic, strong) NSDate *startedPlayingAt;
@property (nonatomic, assign) LWPlayerStatus status;
@end

@implementation LWPlayer

LW_SINGLETON(sharedInstance)

- (instancetype)initSingleton {
    self = [super init];
    if (!self) return nil;

    _status = LWPlayerStatusUndefined;
    _volume = 1.0;
    _spectrumWatchers = NSMutableDictionary.new;

    return self;
}

// MARK: - Setup

// The stream URL comes from the backend and can be absent, so the channel is turned away before
// anything is built from it.
- (BOOL)canPlayChannel:(LWChannel *)channel {
    if (channel.streamURL) {
        return YES;
    }

    LWLogError(@"channel '%@' carries no stream URL", channel.name);
    [NSNotificationCenter.defaultCenter postNotificationName:LWPlayerErrorPlayingNotification
                                                      object:nil
                                                    userInfo:@{ kUserInfoPlayingChannelKey: channel }];
    return NO;
}

- (void)setupPlayerWithChannel:(nonnull LWChannel *)channel {
    if (![self canPlayChannel:channel]) {
        return;
    }

    let notificationCenter = NSNotificationCenter.defaultCenter;

    switch (self.status) {
        case LWPlayerStatusUndefined:
        case LWPlayerStatusEnded: {
            [self startChannel:channel];
            break;
        }

        case LWPlayerStatusPaused: {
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
            [notificationCenter postNotificationName:LWPlayerDidChangedChannelNotification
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
        LWLogError(@"Before playing, please set a channel using 'setupPlayerWithChannel:'");
        return;
    }

    [self startChannel:self.currentChannel];
}

- (void)resume {
    if (!self.currentChannel) {
        LWLogError(@"Before playing, please set a channel using 'setupPlayerWithChannel:'");
        return;
    }

    // Opened afresh, because a live stream carried on without us. What comes back is the broadcast as
    // it stands now, not the moment it was left at.
    [self startChannel:self.currentChannel];

    [NSNotificationCenter.defaultCenter postNotificationName:LWPlayerDidResumePlayingNotification
                                                      object:nil
                                                    userInfo:@{ kUserInfoPlayingChannelKey: self.currentChannel }];
}

// There is no holding a live stream, so this closes the connection and keeps the channel. What it is
// not is a mute: a connection that stays open goes on using the line and goes on counting as a listener
// for a broadcast nobody is listening to. -resume opens it again, wherever the broadcast has got to.
- (void)pause {
    if (!self.currentChannel) {
        LWLogInfo(@"Nothing to pause. The player isn't playing.");
        return;
    }

    [self.stream stop];
    self.stream = nil;
    [self stopPlayingTimeTimer];
    self.status = LWPlayerStatusPaused;

    [NSNotificationCenter.defaultCenter postNotificationName:LWPlayerDidPausePlayingNotification
                                                      object:nil
                                                    userInfo:@{ kUserInfoPlayingChannelKey: self.currentChannel }];
}

- (void)stop {
    if (!self.currentChannel) {
        LWLogInfo(@"Nothing to stop. The player isn't playing.");
        return;
    }

    let channel = self.currentChannel;

    [self.stream stop];
    self.stream = nil;
    [self stopPlayingTimeTimer];
    self.status = LWPlayerStatusUndefined;
    self.currentChannel = nil;

    [NSNotificationCenter.defaultCenter postNotificationName:LWPlayerDidStopPlayingNotification
                                                      object:nil
                                                    userInfo:@{ kUserInfoPlayingChannelKey: channel }];
}

- (void)togglePlayback {
    switch (self.status) {
        case LWPlayerStatusPaused:
        case LWPlayerStatusEnded:
            [self resume];
            break;

        case LWPlayerStatusPlaying:
        case LWPlayerStatusWaiting:
            [self pause];
            break;

        case LWPlayerStatusUndefined:
            break;
    }
}

// MARK: - Custom Accessors

- (void)setVolume:(float)volume {
    _volume = volume;
    self.stream.volume = _volume;

    // The speaker's own control, because whilst the audio is over there the mixer here is silent and
    // moving it would change nothing anybody can hear.
    self.airPlayOutput.volume = _volume;
}

// MARK: - Where the audio goes

- (void)playToAirPlayReceiver:(LWAirPlayReceiver *)receiver completionHandler:(void (^)(NSError *))handler {
    let unchanged = (receiver ? [receiver isEqual:self.airPlayReceiver] : self.airPlayReceiver == nil);
    if (unchanged) {
        if (handler) handler(nil);
        return;
    }

    // Whatever was playing over there stops before anything else, because one session reaches one
    // speaker and a second would run against a clock of its own.
    [self.airPlayOutput close];
    self.airPlayOutput = nil;
    self.airPlayReceiver = nil;

    if (!receiver) {
        [self adoptAirPlayDestination];

        if (handler) handler(nil);
        return;
    }

    let output = [[LWAirPlayOutput alloc] initWithReceiver:receiver senderName:NSApplication.applicationName];
    output.volume = self.volume;

    // Both held weakly, because the output owns this block and would otherwise own itself through it.
    @weakify(self);
    @weakify(output);
    output.endedHandler = ^{
        @strongify(self);
        @strongify(output);
        [self airPlayOutputDidEnd:output];
    };

    // The audio is still on the Mac whilst the pairing runs, so a speaker that refuses leaves
    // everything exactly as it was.
    [output openWithCompletionHandler:^(NSError *error) {
        @strongify(self);

        if (error) {
            [output close];

            if (handler) handler(error);
            return;
        }

        self.airPlayOutput = output;
        self.airPlayReceiver = receiver;
        [self adoptAirPlayDestination];

        if (handler) handler(nil);
    }];
}

/**
 Points the stream at whichever destination is in force.

 Called after every change of destination and after every stream is built, because the stream is made
 afresh for each podcast and after each pause whilst the speaker stays chosen.
 */
- (void)routeStreamToDestination {
    let output = self.airPlayOutput;

    if (output) {
        self.stream.audioHandler = ^(AVAudioPCMBuffer *buffer) {
            [output writeBuffer:buffer];
        };
        self.stream.localOutputSilenced = YES;
    }
    else {
        self.stream.audioHandler = nil;
        self.stream.localOutputSilenced = NO;
    }

    // Whether there is a stream to route at all is the thing that is easy to miss: the destination
    // is chosen against the player, and the stream is made afresh for each podcast.
    LWLogInfo(@"the audio now goes to %@, with %@",
              (output ? self.airPlayReceiver.name : @"this Mac"),
              (self.stream ? @"a stream to route" : @"no stream yet"));
}

- (void)adoptAirPlayDestination {
    [self routeStreamToDestination];

    [NSNotificationCenter.defaultCenter postNotificationName:LWPlayerDidChangeAirPlayDestinationNotification
                                                      object:nil];
}

// The speaker hung up: it went to sleep, something else took it, or the network went. The audio comes
// home rather than stopping, and the row is told, because nobody chose this.
- (void)airPlayOutputDidEnd:(LWAirPlayOutput *)output {
    if (self.airPlayOutput != output) {
        return;
    }

    LWLogInfo(@"the AirPlay speaker '%@' ended the session", self.airPlayReceiver.name);

    [output close];
    self.airPlayOutput = nil;
    self.airPlayReceiver = nil;

    [self adoptAirPlayDestination];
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

- (void)startChannel:(LWChannel *)channel {
    [self.stream stop];

    // The speaker is holding a couple of seconds of the podcast that just stopped, and it would send
    // that out whilst the new one is still connecting. Worse than the delay, a source that has
    // stopped leaves the sender's buffer repeatedly almost empty, so it alternates between the
    // little that is left and silence, which is heard as crackle rather than as an ending.
    [self.airPlayOutput discardHeldAudio];

    self.currentChannel = channel;
    self.status = LWPlayerStatusWaiting;

    let stream = [[LWAudioStream alloc] initWithURL:channel.streamURL];
    stream.volume = self.volume;

    @weakify(self);
    stream.statusHandler = ^(LWAudioStreamStatus status, NSError *error) {
        @strongify(self);
        [self streamDidReportStatus:status error:error];
    };

    self.stream = stream;

    // After it is the player's own, because what is handed to it watches through this object.
    [self updateStreamSpectrumHandler];

    // A speaker chosen earlier keeps the audio, because what was picked is where somebody is
    // listening rather than something about the podcast that was on at the time.
    [self routeStreamToDestination];

    [stream play];

    [self startPlayingTimeTimer];

    [NSNotificationCenter.defaultCenter postNotificationName:LWPlayerDidStartPlayingNotification
                                                      object:nil
                                                    userInfo:@{ kUserInfoPlayingChannelKey: channel }];
}

// The stream reports what it is doing; the player turns that into what the rest of the app watches.
- (void)streamDidReportStatus:(LWAudioStreamStatus)status error:(NSError *)error {
    switch (status) {
        case LWAudioStreamStatusBuffering:
            self.status = LWPlayerStatusWaiting;
            break;

        case LWAudioStreamStatusPlaying:
            self.status = LWPlayerStatusPlaying;
            break;

        case LWAudioStreamStatusIdle:
            // Whoever closed the stream has already said what that means for the player: holding it
            // leaves the channel in place, stopping it takes everything down. Neither is undone here.
            break;

        case LWAudioStreamStatusFailed: {
            self.status = LWPlayerStatusEnded;
            [self stopPlayingTimeTimer];

            if ([self.delegate respondsToSelector:@selector(playerDidFailWithError:)]) {
                [self.delegate playerDidFailWithError:error];
            }

            if (self.currentChannel) {
                [NSNotificationCenter.defaultCenter postNotificationName:LWPlayerErrorPlayingNotification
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
