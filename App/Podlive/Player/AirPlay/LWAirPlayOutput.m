//
//  Created by Frank Gregor on 21.09.26.
//  Copyright © 2026 cocoa:naut. All rights reserved.
//

#import "LWAirPlayOutput.h"
#import "LWAirPlayReceiver.h"

#import "PlayableAirplay.h"

NSErrorDomain const LWAirPlayOutputErrorDomain = @"com.cocoanaut.Podlive.AirPlayOutput";

// What AirPlay carries. Nothing else goes over the wire, so whatever the stream turned out to be is
// converted to this first.
static const double kAirPlaySampleRate = PA_SAMPLE_RATE;
static const AVAudioChannelCount kAirPlayChannelCount = PA_CHANNELS;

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
    pa_session_set_volume(self.session, _volume);
    [self.sessionLock unlock];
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

            pa_session_set_volume(session, self.volume);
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
    dispatch_async(self.sessionQueue, ^{
        pa_session_close(session);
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
    if (!converted || converted.frameLength == 0) return;

    let frames = converted.int16ChannelData;
    if (!frames) return;

    // Interleaved, so every sample sits in the first channel's block.
    if (!pa_session_write(session, frames[0], converted.frameLength) && !pa_session_is_running(session)) {
        [self reportEnded];
    }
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
