//
//  LWAirPlayOutputTimingTests.m
//  How long the audio thread holds a session pointer it has not used yet.
//
//  Copyright © 2026 LAYERED. All rights reserved.
//

#import <XCTest/XCTest.h>

#import "LWAirPlayReceiver.h"
#import "LWPrivateInterfaces.h"

/**
 The width of the window in #114, kept as something that can be re-run.

 `writeBuffer:` reads the session pointer under the lock, releases the lock, converts the buffer and
 uses the pointer afterwards. Whatever the conversion costs is how long the audio thread holds a
 pointer it has not used, and that is the window in which closing the session would free it
 underneath.

 The figure is measured rather than asserted, because it is the only thing that says whether closing
 that window is worth what closing it costs. Nothing here fails on a number: a machine slower than
 this one is not a defect, and pinning a duration would make this red for a reason nobody can act
 on. What it asserts is that the conversion happens and that the figure is real.
 */
@interface LWAirPlayOutputTimingTests : XCTestCase
@end

@implementation LWAirPlayOutputTimingTests

/// How many frames a tap callback carries, which is what the player installs.
static const AVAudioFrameCount kTapFrames = 2048;

/// How far apart those callbacks are at 44100, which is what the window is measured against.
static const double kCallbackInterval = (double)kTapFrames / 44100.0;

- (void)testHowLongTheAudioThreadHoldsAPointerItHasNotUsed {
    let receiver = [[LWAirPlayReceiver alloc] initWithIdentifier:@"timing"
                                                            name:@"Timing"
                                                            host:@"timing.invalid"
                                                            port:7000
                                                           model:@"One"
                                                    manufacturer:@"Sonos"];
    let output = [[LWAirPlayOutput alloc] initWithReceiver:receiver senderName:@"Tests"];

    let format = [[AVAudioFormat alloc] initStandardFormatWithSampleRate:44100 channels:2];
    let buffer = [[AVAudioPCMBuffer alloc] initWithPCMFormat:format frameCapacity:kTapFrames];
    buffer.frameLength = kTapFrames;

    // Warmed first, because the converter is built on the first call and that one is not the one
    // the audio thread pays for.
    XCTAssertNotNil([output convertBuffer:buffer]);

    let rounds = 2000;
    let started = CFAbsoluteTimeGetCurrent();
    for (NSInteger round = 0; round < rounds; round++) {
        [output convertBuffer:buffer];
    }
    let each = (CFAbsoluteTimeGetCurrent() - started) / rounds;

    XCTAssertGreaterThan(each, 0);

    NSLog(@"AirPlay conversion of %u frames at 44100: %.1f microseconds, "
           "which is %.3f per cent of the %.0f ms between callbacks",
          kTapFrames, each * 1e6, each / kCallbackInterval * 100.0, kCallbackInterval * 1000.0);
}

@end
