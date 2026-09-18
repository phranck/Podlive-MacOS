//
//  Created by Frank Gregor on 24/03/2017.
//  Copyright © 2017 cocoa:naut. All rights reserved.
//


@class CCNChannel;

typedef NS_ENUM(NSInteger, CCNPlayerStatus) {
    CCNPlayerStatusPaused,
    CCNPlayerStatusWaiting,
    CCNPlayerStatusPlaying,
    CCNPlayerStatusEnded,
    CCNPlayerStatusUndefined
};


@protocol CCNPlayerDelegate <NSObject>
/// How long this channel has been playing, in seconds, roughly twice a second.
- (void)playerCurrentPlayingTime:(NSTimeInterval)playingTime;

@optional
/// The stream stopped arriving, or never started. A live stream has no proper end, so this is the only
/// way playing comes to an end without somebody asking for it.
- (void)playerDidFailWithError:(nullable NSError *)error;
@end

@interface CCNPlayer : NSObject

+ (nonnull instancetype)sharedInstance;
- (void)setupPlayerWithChannel:(nonnull CCNChannel *)channel;

@property (nullable, nonatomic, weak) id<CCNPlayerDelegate> delegate;
@property (nonnull, nonatomic, readonly) CCNChannel *currentChannel;
@property (nonatomic, readonly) CCNPlayerStatus status;
@property (nonatomic) float volume;

/**
 Asks to be told the loudness of each band of the spectrum, from low to high.

 Each figure runs from 0 to 1, and the handler is called on the main thread. Nothing is measured whilst
 nobody is watching, so a player nobody is looking at costs no arithmetic; several watchers are allowed,
 because the window and the menu bar panel both show the same sound.

 @param handler Called with the bands as they are measured.
 @return A token to hand back when the bands are no longer wanted.
 */
- (nonnull id)addSpectrumWatcher:(nonnull void (^)(NSArray<NSNumber *> *_Nonnull bands))handler;

/**
 Stops telling this watcher.

 @param token What -addSpectrumWatcher: handed back.
 */
- (void)removeSpectrumWatcher:(nonnull id)token;

- (void)play;
- (void)resume;
- (void)pause;
- (void)stop;

/**
 Pauses what is playing, or picks it up again where it was paused or ended.

 Does nothing whilst no channel is loaded. The play/pause button and the space bar both come through
 here, so the two can never disagree about what the key does.
 */
- (void)togglePlayback;

@end

FOUNDATION_EXTERN const CGFloat kCCNPlayerViewHeight;
