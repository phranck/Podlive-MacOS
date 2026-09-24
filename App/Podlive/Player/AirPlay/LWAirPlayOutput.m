//
//  Created by Frank Gregor on 21.09.26.
//  Copyright © 2026 LAYERED. All rights reserved.
//

#import "LWAirPlayOutput.h"
#import "LWAirPlayReceiver.h"

#import "PlayableAirplay.h"

NSErrorDomain const LWAirPlayOutputErrorDomain = @"com.cocoanaut.Podlive.AirPlayOutput";

// What AirPlay carries. Nothing else goes over the wire, so whatever the stream turned out to be is
// converted to this first.
static const double kAirPlaySampleRate = PA_SAMPLE_RATE;
static const AVAudioChannelCount kAirPlayChannelCount = PA_CHANNELS;

// The quietest attenuation the session carries. Its fraction runs linearly from this to nothing at
// all, and nought means muted rather than one step quieter, so there is nothing below this but
// silence.
static const float kAirPlayQuietestDecibels = -30.0f;

@interface LWAirPlayOutput ()
@property (nonatomic, readwrite) LWAirPlayReceiver *receiver;
@property (nonatomic, copy) NSString *senderName;

@property (nonatomic, assign) PASession *session;

// Built from the first buffer that arrives, because the stream's format is not known before then.
@property (nonatomic, strong, nullable) AVAudioConverter *converter;
@property (nonatomic, strong) AVAudioFormat *airPlayFormat;

// Opening blocks for as long as the pairing takes, and closing waits for the sender's thread, so
// both happen here rather than on whichever thread asked.
@property (nonatomic, strong) dispatch_queue_t sessionQueue;

// The session is opened and closed on one queue and written from the audio thread, so the pointer
// itself needs guarding even though what it points at does not.
@property (nonatomic, strong) NSLock *sessionLock;

// What the last stretch of writing looked like, summed up rather than said per buffer, because there
// are dozens of those a second and a line each would bury everything else.
@property (nonatomic, assign) NSUInteger framesTaken;
@property (nonatomic, assign) NSUInteger framesRefused;
@property (nonatomic, assign) float peakSinceReport;
@property (nonatomic, assign) NSTimeInterval lastReportedAt;

// The session counts the silence it has invented from when it opened, so what happened in the last
// stretch is the difference between two readings.
@property (nonatomic, assign) double inventedAtLastReport;
@end

@implementation LWAirPlayOutput

- (instancetype)initWithReceiver:(LWAirPlayReceiver *)receiver senderName:(NSString *)senderName {
    self = [super init];
    if (!self) return nil;

    _receiver = receiver;
    _senderName = [senderName copy];
    _volume = 1.0f;
    _sessionQueue = dispatch_queue_create("com.cocoanaut.Podlive.airplay", DISPATCH_QUEUE_SERIAL);
    _sessionLock = NSLock.new;
    _airPlayFormat = [[AVAudioFormat alloc] initWithCommonFormat:AVAudioPCMFormatInt16
                                                      sampleRate:kAirPlaySampleRate
                                                        channels:kAirPlayChannelCount
                                                     interleaved:YES];

    return self;
}

- (void)dealloc {
    [self close];
}

// MARK: - Custom Accessors

- (BOOL)isRunning {
    [self.sessionLock lock];
    let running = pa_session_is_running(self.session);
    [self.sessionLock unlock];

    return running;
}

- (void)setVolume:(float)volume {
    _volume = MIN(MAX(volume, 0.0f), 1.0f);

    [self.sessionLock lock];
    pa_session_set_volume(self.session, [LWAirPlayOutput sessionVolumeForVolume:_volume]);
    [self.sessionLock unlock];
}

/**
 What the session is handed for a volume, so one slider position means one attenuation everywhere.

 The local mixer takes the volume as an amplitude, where 0.3 is an attenuation of 10.5 dB. The
 session takes a fraction of its own range, which runs linearly in decibels from -30 to 0, so the
 same 0.3 passed on unchanged would be 21 dB and the level would jump whenever the destination
 changed. Reading the volume as an amplitude and handing over the fraction that carries those same
 decibels settles it. The two destinations are still not equally loud, because the speakers differ.

 @param volume The volume, from 0 for silence to 1 for full, already in range.
 @return The fraction `pa_session_set_volume` takes. Nought is silence, which the session sends as
         muted, and so is anything quieter than -30 dB, which the protocol has no room for.
 */
+ (float)sessionVolumeForVolume:(float)volume {
    if (volume <= 0.0f) return 0.0f;

    let decibels = 20.0f * log10f(MIN(volume, 1.0f));
    if (decibels <= kAirPlayQuietestDecibels) return 0.0f;

    return (decibels - kAirPlayQuietestDecibels) / fabsf(kAirPlayQuietestDecibels);
}

// MARK: - The session

- (void)openWithCompletionHandler:(void (^)(NSError *_Nullable))handler {
    @weakify(self);
    dispatch_async(self.sessionQueue, ^{
        @strongify(self);
        if (!self) return;

        PAResult result = PAResultOK;
        let session = pa_session_open(self.receiver.host.UTF8String,
                                      self.receiver.port,
                                      self.senderName.UTF8String,
                                      &result);

        if (session) {
            [self.sessionLock lock];
            self.session = session;
            [self.sessionLock unlock];

            pa_session_set_volume(session, [LWAirPlayOutput sessionVolumeForVolume:self.volume]);
        }

        let error = session ? nil : [LWAirPlayOutput errorForResult:result];

        dispatch_async(dispatch_get_main_queue(), ^{
            handler(error);
        });
    });
}

- (void)close {
    [self.sessionLock lock];
    let session = self.session;
    self.session = NULL;
    [self.sessionLock unlock];

    if (!session) return;

    // Waits for the sender's own thread, which is why it is not done on the caller's.
    let name = self.receiver.name;
    dispatch_async(self.sessionQueue, ^{
        // The figures come back from closing rather than being fetched afterwards, because closing
        // releases what the pointer names. This is the only chance to read how the session went, and
        // it is the moment somebody wants to know.
        PASessionReport report = {0};
        pa_session_close(session, &report);

        if (report.inventedPackets > 0 || report.fellBehind > 0) {
            LWLogInfo(@"AirPlay '%@' ended: %.2f s invented over %zu packet(s), %.1f s waited, "
                       "%zu time(s) behind the anchor",
                      name, report.inventedSeconds, report.inventedPackets,
                      report.waitedSeconds, report.fellBehind);
        }
    });
}

// MARK: - The audio

- (void)writeBuffer:(AVAudioPCMBuffer *)buffer {
    if (buffer.frameLength == 0) return;

    [self.sessionLock lock];
    let session = self.session;
    [self.sessionLock unlock];

    if (!session) return;

    let converted = [self convertBuffer:buffer];
    if (!converted || converted.frameLength == 0) {
        [self noteWriteOfFrames:0 taken:NO peak:0.0f];
        return;
    }

    let frames = converted.int16ChannelData;
    if (!frames) {
        [self noteWriteOfFrames:0 taken:NO peak:0.0f];
        return;
    }

    // Interleaved, so every sample sits in the first channel's block.
    let taken = pa_session_write(session, frames[0], converted.frameLength);

    [self noteWriteOfFrames:converted.frameLength
                      taken:taken
                       peak:[LWAirPlayOutput peakOfBuffer:converted]];

    if (!taken && !pa_session_is_running(session)) {
        [self reportEnded];
    }
}

- (NSUInteger)discardHeldAudio {
    [self.sessionLock lock];
    let session = self.session;
    [self.sessionLock unlock];

    if (!session) return 0;

    // The converter is left alone. It keeps what it has not emitted yet between calls, which after a
    // change of podcast is about seven milliseconds belonging to the one that stopped, and clearing
    // it from here would mean writing a pointer the audio thread reads. It replaces itself anyway as
    // soon as the new stream arrives in a different format.
    let frames = pa_session_discard_held_audio(session);

    LWLogInfo(@"AirPlay '%@': dropped %.2f s the speaker had not played yet",
              self.receiver.name, (double)frames / kAirPlaySampleRate);

    return frames;
}

- (nullable AVAudioPCMBuffer *)convertBuffer:(AVAudioPCMBuffer *)buffer {
    if (!self.converter || ![self.converter.inputFormat isEqual:buffer.format]) {
        self.converter = [[AVAudioConverter alloc] initFromFormat:buffer.format toFormat:self.airPlayFormat];
        if (!self.converter) return nil;
    }

    // Room for the rate change, plus a frame so a ratio that does not divide evenly still fits.
    let ratio = self.airPlayFormat.sampleRate / buffer.format.sampleRate;
    let capacity = (AVAudioFrameCount)(buffer.frameLength * ratio) + 1;
    let converted = [[AVAudioPCMBuffer alloc] initWithPCMFormat:self.airPlayFormat frameCapacity:capacity];
    if (!converted) return nil;

    __block BOOL handedOver = NO;
    NSError *error = nil;
    let outcome = [self.converter convertToBuffer:converted error:&error withInputFromBlock:^AVAudioBuffer *(AVAudioPacketCount count, AVAudioConverterInputStatus *status) {
        if (handedOver) {
            *status = AVAudioConverterInputStatus_NoDataNow;
            return nil;
        }

        handedOver = YES;
        *status = AVAudioConverterInputStatus_HaveData;

        return buffer;
    }];

    return outcome == AVAudioConverterOutputStatus_Error ? nil : converted;
}

// MARK: - Private

/**
 Counts one write, and says every few seconds what the stretch since the last line looked like.

 A speaker plays what it has been sent and reports PLAYING either way, so what a single line cannot
 answer is whether the audio kept arriving. Seconds of frames against seconds of wall clock says
 that: a sender fed in real time takes about as many seconds of audio as pass.

 @param frameCount How many frames the write offered, or zero where the conversion produced none.
 @param taken      Whether the sender took them.
 @param peak       The loudest sample in them, as a fraction of full scale.
 */
- (void)noteWriteOfFrames:(AVAudioFrameCount)frameCount taken:(BOOL)taken peak:(float)peak {
    // Often enough to see a stream dry up, seldom enough to stay readable.
    static const NSTimeInterval kReportInterval = 5.0;

    if (taken) {
        self.framesTaken += frameCount;
    }
    else {
        self.framesRefused += frameCount;
    }

    self.peakSinceReport = MAX(self.peakSinceReport, peak);

    let now = NSDate.timeIntervalSinceReferenceDate;
    if (self.lastReportedAt == 0.0) {
        self.lastReportedAt = now;
        return;
    }

    let elapsed = now - self.lastReportedAt;
    if (elapsed < kReportInterval) return;

    let secondsTaken = (double)self.framesTaken / kAirPlaySampleRate;
    let secondsRefused = (double)self.framesRefused / kAirPlaySampleRate;
    let loudest = self.peakSinceReport;
    let name = self.receiver.name;

    self.framesTaken = 0;
    self.framesRefused = 0;
    self.peakSinceReport = 0.0f;
    self.lastReportedAt = now;

    // On the session's own queue, which is where closing runs. Taking the pointer under the lock
    // and then calling through it once the lock is released protects nothing: closing nils the
    // property under that same lock and releases the session afterwards, so a pointer that was
    // alive when it was read can be dead by the time it is used. The queue is serial, so a read
    // placed on it either happens before the close or does not happen at all.
    @weakify(self);
    dispatch_async(self.sessionQueue, ^{
        @strongify(self);
        if (!self) return;

        // What the speaker had to be given because nothing arrived in time. Taken as a difference,
        // because the session counts from when it opened and what matters is this stretch. A hole
        // in the audio is heard as crackle and gets blamed on the speaker, so it belongs on the
        // same line as the rest.
        let invented = pa_session_invented_seconds(self.session);
        let inventedHere = invented - self.inventedAtLastReport;
        self.inventedAtLastReport = invented;

        LWLogInfo(@"AirPlay '%@': %.1f s taken, %.1f s refused, %.2f s invented, over %.1f s, "
                   "peak %.4f, session %@",
                  name, secondsTaken, secondsRefused, inventedHere, elapsed, loudest,
                  (self.session ? @"running" : @"not running"));
    });
}

/// The loudest sample in a buffer, as a fraction of full scale, whatever format it is carried in.
+ (float)peakOfBuffer:(nullable AVAudioPCMBuffer *)buffer {
    if (!buffer || buffer.frameLength == 0) return 0.0f;

    let channels = buffer.format.channelCount;
    let frames = buffer.frameLength;
    let blocks = (buffer.format.isInterleaved ? 1 : channels);
    let samplesPerBlock = (buffer.format.isInterleaved ? frames * channels : frames);

    float peak = 0.0f;

    if (buffer.floatChannelData) {
        for (AVAudioChannelCount block = 0; block < blocks; block++) {
            let samples = buffer.floatChannelData[block];
            for (AVAudioFrameCount index = 0; index < samplesPerBlock; index++) {
                peak = MAX(peak, fabsf(samples[index]));
            }
        }
    }
    else if (buffer.int16ChannelData) {
        for (AVAudioChannelCount block = 0; block < blocks; block++) {
            let samples = buffer.int16ChannelData[block];
            for (AVAudioFrameCount index = 0; index < samplesPerBlock; index++) {
                peak = MAX(peak, fabsf((float)samples[index]) / (float)INT16_MAX);
            }
        }
    }

    return peak;
}

- (void)reportEnded {
    @weakify(self);
    dispatch_async(dispatch_get_main_queue(), ^{
        @strongify(self);
        if (!self.endedHandler) return;

        self.endedHandler();
    });
}

+ (NSError *)errorForResult:(PAResult)result {
    LWAirPlayOutputError code;
    switch (result) {
        case PAResultUnreachable:    code = LWAirPlayOutputErrorUnreachable;    break;
        case PAResultPairingRefused: code = LWAirPlayOutputErrorPairingRefused; break;
        case PAResultSessionEnded:   code = LWAirPlayOutputErrorSessionEnded;   break;
        default:                     code = LWAirPlayOutputErrorSenderFailed;   break;
    }

    // The library's own sentence is written for a log. What a person reads comes from whoever shows
    // the failure, which knows the name of the speaker and this does not.
    let reason = @(pa_result_description(result));

    return [NSError errorWithDomain:LWAirPlayOutputErrorDomain
                               code:code
                           userInfo:@{ NSDebugDescriptionErrorKey: reason }];
}

@end
