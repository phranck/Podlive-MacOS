//
//  Created by Frank Gregor on 21.09.26.
//  Copyright © 2026 LAYERED. All rights reserved.
//

@import AVFoundation;

@class LWAirPlayReceiver;

NS_ASSUME_NONNULL_BEGIN

/// Errors this class raises itself, as opposed to the ones the network hands it.
FOUNDATION_EXPORT NSErrorDomain const LWAirPlayOutputErrorDomain;

typedef NS_ERROR_ENUM(LWAirPlayOutputErrorDomain, LWAirPlayOutputError) {
    /// The receiver could not be reached at all.
    LWAirPlayOutputErrorUnreachable = 1,

    /// The receiver answered and refused to pair.
    LWAirPlayOutputErrorPairingRefused,

    /// The receiver ended the session after it had been set up.
    LWAirPlayOutputErrorSessionEnded,

    /// The sender failed for a reason nothing here can act on.
    LWAirPlayOutputErrorSenderFailed
};

/**
 Sends the player's audio to one AirPlay speaker.

 Samples come in as the engine produces them, in whatever format the stream turned out to be, and go
 out as the 16 bit stereo at 44100 hertz that AirPlay carries. The conversion is set up from the
 first buffer that arrives, because the stream's own format is not known until then.

 One output reaches one speaker. Two of them would each start a timeline against their own clock, so
 the speakers would drift apart within a minute.
 */
@interface LWAirPlayOutput : NSObject

/**
 @param receiver   Where to play, as the browser reported it.
 @param senderName What the speaker shows as the source, such as "Podlive".
 */
- (instancetype)initWithReceiver:(LWAirPlayReceiver *)receiver
                      senderName:(NSString *)senderName NS_DESIGNATED_INITIALIZER;
- (instancetype)init NS_UNAVAILABLE;

@property (nonatomic, readonly) LWAirPlayReceiver *receiver;

/// Whether the speaker is still taking audio.
@property (nonatomic, readonly, getter=isRunning) BOOL running;

/**
 The speaker's own volume, from 0 to 1. It moves the speaker's control rather than the samples.

 Read as an amplitude, which is how the local mixer reads it, so a position means the same
 attenuation whichever way the audio goes. Below -30 dB, which is a volume of about 0.03, the
 protocol carries nothing but silence and the speaker is muted.
 */
@property (nonatomic, assign) float volume;

/// Called on the main thread when the speaker ends the session by itself, so the player can come home.
@property (nonatomic, copy, nullable) void (^endedHandler)(void);

/**
 Pairs with the speaker.

 Pairing is several round trips and a speaker that was asleep takes a moment, so the work happens off
 the calling thread and the handler arrives on the main thread once it is settled.

 @param handler Called with nil once audio can be sent, or with what went wrong.
 */
- (void)openWithCompletionHandler:(void (^)(NSError *_Nullable error))handler;

/**
 Hands the speaker the next audio.

 Safe to call from the audio thread: it converts and hands over without waiting, and a speaker that
 has not caught up simply loses those frames, which for a live stream is the right answer.
 */
- (void)writeBuffer:(AVAudioPCMBuffer *)buffer;

/**
 Throws away the audio the speaker has been handed and has not played.

 For a change of podcast, where the previous one is holding a couple of seconds that would otherwise
 go out whilst the new one is still connecting. It also stops the crackle that a source trickling to
 a stop produces, because the session then sends silence rather than alternating between the last
 few frames and nothing.

 The session stays up, so the speaker is not paired again. What it cannot take back is what already
 reached the speaker, so the cut is heard a second or two later.

 @return How many frames were thrown away, which is nought when no speaker is chosen.
 */
- (NSUInteger)discardHeldAudio;

/// Ends the session. Calling it twice changes nothing, and releasing the output does it anyway.
- (void)close;

@end

NS_ASSUME_NONNULL_END
