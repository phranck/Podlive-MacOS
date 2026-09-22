//
//  Created by Frank Gregor on 24/03/2017.
//  Copyright © 2017 cocoa:naut. All rights reserved.
//


@class LWAirPlayReceiver;
@class LWChannel;

typedef NS_ENUM(NSInteger, LWPlayerStatus) {
    LWPlayerStatusPaused,
    LWPlayerStatusWaiting,
    LWPlayerStatusPlaying,
    LWPlayerStatusEnded,
    LWPlayerStatusUndefined
};


@protocol LWPlayerDelegate <NSObject>
/// How long this channel has been playing, in seconds, roughly twice a second.
- (void)playerCurrentPlayingTime:(NSTimeInterval)playingTime;

@optional
/// The stream stopped arriving, or never started. A live stream has no proper end, so this is the only
/// way playing comes to an end without somebody asking for it.
- (void)playerDidFailWithError:(nullable NSError *)error;
@end

@interface LWPlayer : NSObject

+ (nonnull instancetype)sharedInstance;
- (void)setupPlayerWithChannel:(nonnull LWChannel *)channel;

@property (nullable, nonatomic, weak) id<LWPlayerDelegate> delegate;
@property (nonnull, nonatomic, readonly) LWChannel *currentChannel;
@property (nonatomic, readonly) LWPlayerStatus status;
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

/**
 The AirPlay speaker the audio is going to, or nil whilst it stays on this Mac.

 It survives a pause and a change of podcast, because it is where somebody is listening rather than
 something about the podcast. It is given up only when they choose the Mac again or the speaker ends
 the session itself.
 */
@property (nullable, nonatomic, readonly) LWAirPlayReceiver *airPlayReceiver;

/**
 Sends the audio to an AirPlay speaker, or brings it back to this Mac.

 Pairing with a speaker takes a couple of seconds, so the handler is what says whether it worked. A
 speaker that refuses leaves everything as it was, sounding on the Mac.

 @param receiver The speaker to play to, or nil for this Mac.
 @param handler  Called on the main thread with nil once the audio has moved, or with what went wrong.
 */
- (void)playToAirPlayReceiver:(nullable LWAirPlayReceiver *)receiver
            completionHandler:(nullable void (^)(NSError *_Nullable error))handler;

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

FOUNDATION_EXTERN const CGFloat kLWPlayerViewHeight;
