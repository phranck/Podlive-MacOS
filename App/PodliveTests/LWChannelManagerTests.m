//
//  LWChannelManagerTests.m
//  A figure that arrives over the live connection reaches whatever shows the podcast.
//
//  Copyright © 2026 LAYERED. All rights reserved.
//

#import <XCTest/XCTest.h>
#import <Cocoa/Cocoa.h>

#import "LWPrivateInterfaces.h"
#import "LWChannel.h"
#import "NSString+Podlive.h"

/// An identifier no podcast on either backend carries, so nothing the host application shows is touched.
static NSString *const kTestChannelId = @"podlive-tests-listener-count";

/// Long enough for a fetch the host application started at launch to come back.
static const NSTimeInterval kFetchTimeout = 30.0;

/**
 The channel manager against a grid item that shows one of its podcasts.

 The manager fetches the list again whenever a podcast changes state, and the live connection writes a
 new listener count into the channel the manager holds. The grid keeps the items that stay where they
 are, and each item holds the channel it was built with.

 The manager is the application's own, because it is a singleton, so what it held is put back after
 each test.
 */
@interface LWChannelManagerTests : XCTestCase
@property (nonatomic, copy) NSArray<LWChannel *> *liveChannelsBefore;
@property (nonatomic, copy) NSArray<LWChannel *> *offlineChannelsBefore;
@end

@implementation LWChannelManagerTests

- (void)setUp {
    [super setUp];

    let manager = LWChannelManager.sharedManager;

    // A fetch the application started may still be on its way, and its answer would replace the lists
    // this test puts in place.
    if ([[manager valueForKey:@"fetching"] boolValue]) {
        let idle = [[XCTNSPredicateExpectation alloc] initWithPredicate:[NSPredicate predicateWithBlock:^BOOL(id object, NSDictionary *bindings) {
            return ![[manager valueForKey:@"fetching"] boolValue];
        }] object:nil];
        [self waitForExpectations:@[idle] timeout:kFetchTimeout];
    }

    self.liveChannelsBefore = [manager valueForKey:@"liveChannels"];
    self.offlineChannelsBefore = [manager valueForKey:@"offlineChannels"];
}

- (void)tearDown {
    let manager = LWChannelManager.sharedManager;
    [manager setValue:self.liveChannelsBefore forKey:@"liveChannels"];
    [manager setValue:self.offlineChannelsBefore forKey:@"offlineChannels"];

    [super tearDown];
}

/// The podcast as a fetch hands it over, which is a new object every time: live, with this many listening.
- (PFObject *)fetchedChannelWithListeners:(NSInteger)listeners {
    // Made as a new object rather than one without data, because a channel reads fields this one never
    // sets, and a missing field on an object without data raises where a fetched one answers nil.
    let object = [PFObject objectWithClassName:kLWChannelClassName dictionary:@{
        LWChannelFieldName: @"Podlive Tests",
        LWChannelFieldState: @"live",
        LWChannelFieldListenerCount: @(listeners),
        LWChannelFieldIsEnabled: @YES,
    }];
    object.objectId = kTestChannelId;

    return object;
}

- (void)testAListenerCountReachesAGridItemBuiltBeforeTheListWasFetchedAgain {
    let manager = LWChannelManager.sharedManager;
    [manager takeFetchedObjects:@[ [self fetchedChannelWithListeners:5] ] error:nil];

    let item = LWChannelGridItem.new;
    (void)item.view;
    item.channel = [manager loadedChannelWithId:kTestChannelId];

    // Another podcast changing state has the list fetched again, and this one stays where it stands.
    [manager takeFetchedObjects:@[ [self fetchedChannelWithListeners:5] ] error:nil];

    [manager handleLiveQueryEvent:LWLiveQueryEventUpdate forChannelObject:@{
        kLWChannelObjectIdKey: kTestChannelId,
        LWChannelFieldState: @"live",
        LWChannelFieldListenerCount: @9,
    }];

    let expected = [NSString stringWithFormat:[NSString listenerCountPluralFormatString], (NSInteger)9];
    XCTAssertEqualObjects(item.contentView.channelStatusLabel.stringValue, expected);
}

@end
