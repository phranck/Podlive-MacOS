//
//  LWAudioStreamTapTests.m
//  The one tap a player node carries, decided from more than one thread.
//
//  Copyright © 2026 LAYERED. All rights reserved.
//

#import <XCTest/XCTest.h>

#import "LWPrivateInterfaces.h"

/**
 The playback tap, which is where issue #108 crashed the application.

 A node carries one tap per bus and installing a second one throws rather than
 replacing the first, and the exception comes out of AVFAudio uncaught. The
 decision to install is made on the URL session's own queue, where the engine is
 built once the stream's format is known, and again on the main thread every
 time a handler is set. Both used to read one plain flag.
 */
@interface LWAudioStreamTapTests : XCTestCase
@end

@implementation LWAudioStreamTapTests

/// Linear PCM at 44100, stereo, which is what a player node renders.
static AudioStreamBasicDescription LWTestStreamDescription(void) {
    AudioStreamBasicDescription description = {0};
    description.mSampleRate = 44100;
    description.mFormatID = kAudioFormatLinearPCM;
    description.mFormatFlags = kAudioFormatFlagIsFloat | kAudioFormatFlagIsPacked;
    description.mChannelsPerFrame = 2;
    description.mBitsPerChannel = 32;
    description.mFramesPerPacket = 1;
    description.mBytesPerFrame = 8;
    description.mBytesPerPacket = 8;

    return description;
}

/// A stream with its engine standing, which is what the tap needs to exist at all.
- (LWAudioStream *)readyStream {
    let stream = [[LWAudioStream alloc] initWithURL:[NSURL URLWithString:@"https://example.invalid/stream"]];
    [stream adoptStreamDescription:LWTestStreamDescription()];

    return stream;
}

// MARK: - What the flag is for

- (void)testATapStandsWhileAHandlerWantsItAndGoesWhenNobodyDoes {
    let stream = [self readyStream];
    XCTAssertFalse(stream.tapInstalled, @"nothing has asked for one yet");

    stream.audioHandler = ^(AVAudioPCMBuffer *buffer) {};
    XCTAssertTrue(stream.tapInstalled);

    // Still wanted by the other handler, so it stays rather than being taken
    // down and put back.
    stream.spectrumHandler = ^(NSArray<NSNumber *> *bands) {};
    XCTAssertTrue(stream.tapInstalled);

    stream.audioHandler = nil;
    XCTAssertTrue(stream.tapInstalled, @"the spectrum still wants it");

    stream.spectrumHandler = nil;
    XCTAssertFalse(stream.tapInstalled);
}

- (void)testAskingForTheSameStateTwiceDoesNotInstallASecondTap {
    let stream = [self readyStream];

    stream.audioHandler = ^(AVAudioPCMBuffer *buffer) {};

    // The second install is the one that throws, so this is the plain form of
    // the crash: no concurrency, just the decision made twice.
    XCTAssertNoThrow([stream updatePlaybackTap]);
    XCTAssertNoThrow([stream updatePlaybackTap]);
    XCTAssertTrue(stream.tapInstalled);
}

// MARK: - The race that crashed it

- (void)testTheTapSurvivesTwoThreadsDecidingAtOnce {
    // Without the lock this aborts the process rather than failing, because the
    // exception comes out of AVFAudio and nothing catches it. So a green run
    // here is the whole assertion, and a broken one takes the test runner with
    // it. That is the defect, faithfully.
    let stream = [self readyStream];
    let rounds = 400;

    let finished = [self expectationWithDescription:@"both threads are done"];
    finished.expectedFulfillmentCount = 2;

    let audio = dispatch_queue_create("test.audio.handler", DISPATCH_QUEUE_SERIAL);
    let spectrum = dispatch_queue_create("test.spectrum.handler", DISPATCH_QUEUE_SERIAL);

    dispatch_async(audio, ^{
        for (NSInteger round = 0; round < rounds; round++) {
            stream.audioHandler = (round % 2 == 0) ? ^(AVAudioPCMBuffer *buffer) {} : nil;
        }
        [finished fulfill];
    });

    dispatch_async(spectrum, ^{
        for (NSInteger round = 0; round < rounds; round++) {
            stream.spectrumHandler = (round % 2 == 0) ? ^(NSArray<NSNumber *> *bands) {} : nil;
        }
        [finished fulfill];
    });

    [self waitForExpectations:@[finished] timeout:30];

    // Whatever order they landed in, the flag and the node agree at the end.
    stream.audioHandler = nil;
    stream.spectrumHandler = nil;
    XCTAssertFalse(stream.tapInstalled);
}

- (void)testTearingDownWhilstTheTapIsBeingDecidedDoesNotCrash {
    // The second half of the same defect. Invalidating the session stops new
    // delegate calls but not one already running, so teardown can reach the
    // node whilst another thread is installing on it.
    let rounds = 60;
    let finished = [self expectationWithDescription:@"the streams are gone"];
    finished.expectedFulfillmentCount = rounds;

    let stopping = dispatch_queue_create("test.teardown", DISPATCH_QUEUE_CONCURRENT);

    for (NSInteger round = 0; round < rounds; round++) {
        let stream = [self readyStream];

        dispatch_async(stopping, ^{
            stream.audioHandler = ^(AVAudioPCMBuffer *buffer) {};
            [stream stop];
            [finished fulfill];
        });

        stream.spectrumHandler = ^(NSArray<NSNumber *> *bands) {};
    }

    [self waitForExpectations:@[finished] timeout:60];
}

@end
