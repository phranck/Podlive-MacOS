//
//  Created by Frank Gregor on 18/09/2026.
//  Copyright © 2026 cocoa:naut. All rights reserved.
//

NS_ASSUME_NONNULL_BEGIN

typedef NS_ENUM(NSInteger, CCNAudioStreamStatus) {
    /// Nothing is being fetched and nothing is playing.
    CCNAudioStreamStatusIdle = 0,

    /// The connection is open and the first packets are still being gathered.
    CCNAudioStreamStatusBuffering,

    /// Sound is coming out.
    CCNAudioStreamStatusPlaying,

    /// The stream stopped arriving, or never started. The error says which.
    CCNAudioStreamStatusFailed
};


/**
 Plays an endless audio stream, and hands out what it is playing.

 The difference from AVPlayer, which is what this replaces, is the second half of that sentence.
 AVPlayer plays this kind of source perfectly well and gives nothing out: a processing tap on its item
 is created without complaint and never called once, measured over sixteen seconds against a channel
 that was broadcasting. Nothing about a live spectrum is possible from there.

 So the stream is taken apart here instead. The bytes arrive over HTTP, `AudioFileStream` reports the
 audio packets in them, an `AVAudioConverter` turns those into the floating point samples the engine
 wants, and an `AVAudioPlayerNode` plays them. A tap on that node is what the spectrum is drawn from.
 */
@interface CCNAudioStream : NSObject

/// @param url Where the audio comes from. An endless stream is expected; a file would work too.
- (instancetype)initWithURL:(NSURL *)url NS_DESIGNATED_INITIALIZER;
- (instancetype)init NS_UNAVAILABLE;

@property (nonatomic, readonly) NSURL *url;
@property (nonatomic, readonly) CCNAudioStreamStatus status;

/// Between 0 and 1.
@property (nonatomic, assign) float volume;

/// Called on the main thread whenever the status changes. The error is set only for a failure.
@property (nonatomic, copy, nullable) void (^statusHandler)(CCNAudioStreamStatus status, NSError *_Nullable error);

/**
 Called on the main thread with the loudness of each band of the spectrum, from low to high.

 Each figure runs from 0 to 1, where 1 is as loud as the band gets. Set it to nil and no analysis is
 done at all, so a player nobody is watching costs nothing.
 */
@property (nonatomic, copy, nullable) void (^spectrumHandler)(NSArray<NSNumber *> *bands);

/// Opens the connection and starts playing as soon as enough has arrived.
- (void)play;

/**
 Closes the connection and throws away what was gathered.

 There is no holding a live stream: it goes on without whoever stopped listening, so what would be a
 pause elsewhere is this, followed by -play, which comes back in wherever the broadcast has got to. It
 also matters that the connection goes: a listener who has stopped listening is counted as one for as
 long as it stands.
 */
- (void)stop;

@end

NS_ASSUME_NONNULL_END
