//
//  LWChannelGridFlowLayoutTests.m
//  The grid's movements come to an end whether or not anybody can see them.
//
//  Copyright © 2026 LAYERED. All rights reserved.
//

#import <XCTest/XCTest.h>
#import <Cocoa/Cocoa.h>

#import "LWPrivateInterfaces.h"
#import "LWChannelGridFlowLayout.h"

/// Several times as long as any movement of the grid takes, so a test fails only where one never ends.
static const NSTimeInterval kMovementTimeout = 3.0;

/**
 The flow layout in a window that is not on screen.

 That is where the grid is while Podlive lives in the menu bar with its window shut: in memory, on no
 display. The grid shows one change at a time and takes the next only once the movement in hand has
 ended, so a movement that cannot end there stops every update after it.
 */
@interface LWChannelGridFlowLayoutTests : XCTestCase
@property (nonatomic, strong) NSWindow *window;
@property (nonatomic, strong) NSCollectionView *collectionView;
@property (nonatomic, strong) LWChannelGridFlowLayout *layout;
@end

@implementation LWChannelGridFlowLayoutTests

- (void)setUp {
    [super setUp];

    self.window = [[NSWindow alloc] initWithContentRect:NSMakeRect(0, 0, 600, 400)
                                              styleMask:NSWindowStyleMaskTitled
                                                backing:NSBackingStoreBuffered
                                                  defer:NO];
    self.window.releasedWhenClosed = NO;

    self.layout = LWChannelGridFlowLayout.new;
    self.collectionView = [[NSCollectionView alloc] initWithFrame:self.window.contentView.bounds];
    self.collectionView.collectionViewLayout = self.layout;
    [self.window.contentView addSubview:self.collectionView];
}

- (void)tearDown {
    [self.window close];
    self.window = nil;

    [super tearDown];
}

- (void)testTheLiveSectionLeavesWhileTheWindowIsShut {
    XCTAssertFalse(self.window.isVisible);

    let left = [self expectationWithDescription:@"the live section has left"];
    [self.layout collapseLiveSectionWithCompletion:^{
        [left fulfill];
    }];

    [self waitForExpectations:@[left] timeout:kMovementTimeout];
}

- (void)testTheLiveSectionArrivesWhileTheWindowIsShut {
    let arrived = [self expectationWithDescription:@"the live section has arrived"];
    [self.layout revealLiveSectionWithChange:^{} completion:^{
        [arrived fulfill];
    }];

    [self waitForExpectations:@[arrived] timeout:kMovementTimeout];
}

- (void)testAnOpenPodcastClosesWhileTheWindowIsShut {
    let closed = [self expectationWithDescription:@"the open podcast has closed"];
    [self.layout collapseDetailViewWithCompletion:^{
        [closed fulfill];
    }];

    [self waitForExpectations:@[closed] timeout:kMovementTimeout];
    XCTAssertNil(self.layout.selectedIndexPath, @"a closed podcast is still held as the open one");
}

// Shut in the middle of the movement, which takes its display link away before the movement has ended.
- (void)testAMovementUnderWayEndsWhenTheWindowIsShut {
    // On screen first, which the window server confirms a moment after the window is ordered in.
    [self expectationForNotification:NSWindowDidChangeOcclusionStateNotification
                              object:self.window
                             handler:^BOOL(NSNotification *note) {
        return (self.window.occlusionState & NSWindowOcclusionStateVisible) != 0;
    }];
    [self.window orderFrontRegardless];
    [self waitForExpectationsWithTimeout:kMovementTimeout handler:nil];

    __block BOOL finished = NO;
    let left = [self expectationWithDescription:@"the live section has left"];
    [self.layout collapseLiveSectionWithCompletion:^{
        finished = YES;
        [left fulfill];
    }];
    XCTAssertFalse(finished, @"the movement ended before the window was shut, so nothing here is tested");

    [self.window orderOut:nil];

    [self waitForExpectations:@[left] timeout:kMovementTimeout];
}

@end
