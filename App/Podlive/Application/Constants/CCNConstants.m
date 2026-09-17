//
//  Created by Frank Gregor on 21/02/2017.
//  Copyright © 2017 cocoa:naut. All rights reserved.
//

#import "CCNConstants.h"

typedef NS_ENUM(NSInteger, CCNBackendType) {
    CCNBackendTypeTest = 0,
    CCNBackendTypeProduction = 1
};

static NSString *const CCNParseApplicationId = @"ParseApplicationId";
static NSString *const CCNParseClientKey     = @"ParseClientKey";
static NSString *const CCNParseServerUrl     = @"ParseServerUrl";

@implementation CCNConstants

// MARK: - Parse Data

+ (NSString *)parseApplicationId {
    return [self currentBackendValueForKey:CCNParseApplicationId];
}

+ (NSString *)parseClientKey {
    return [self currentBackendValueForKey:CCNParseClientKey];
}

+ (NSString *)parseServerUrl {
    return [self currentBackendValueForKey:CCNParseServerUrl];
}

// Which half of Parse.plist the app talks to is a build-time decision, so the switch lives here once
// rather than in every accessor above.
+ (NSString *)currentBackendValueForKey:(NSString *)key {
#if TESTSERVER
    return [self valueForBackendType:CCNBackendTypeTest withKey:key];
#else
    return [self valueForBackendType:CCNBackendTypeProduction withKey:key];
#endif
}

+ (NSString *)valueForBackendType:(CCNBackendType)backendType withKey:(NSString *)key {
    let parsePlist = [NSBundle.mainBundle pathForResource:@"Parse" ofType:@"plist"];
    if (!parsePlist) {
        CCNLogError(@"Parse.plist is missing from the bundle");
        return nil;
    }

    // Parse.plist ships with the app and is the only source of the server credentials, so a wrong
    // shape here means the app cannot talk to anything. It is worth saying so rather than raising an
    // out-of-bounds exception at launch.
    let parseArray = [NSArray arrayWithContentsOfFile:parsePlist];
    if (backendType >= (CCNBackendType)parseArray.count) {
        CCNLogError(@"Parse.plist has no entry at index %ld", (long)backendType);
        return nil;
    }

    id backendEntry = parseArray[backendType];
    if (![backendEntry isKindOfClass:NSDictionary.class]) {
        CCNLogError(@"Parse.plist entry at index %ld is not a dictionary", (long)backendType);
        return nil;
    }

    return ((NSDictionary *)backendEntry)[key];
}

@end



// Autolayout
const CGFloat kOuterEdgeMargin       = 20.0;
const CGFloat kInnerEdgeMargin       = 8.0;
const CGFloat kInnerEdgeDoubleMargin = kInnerEdgeMargin * 2;
const CGFloat kCCNCornerRadius       = 5.0;



// Push Notifications
NSString *const CCNPushNotificationChannelStateUpdated         = @"CCNPushNotificationChannelStateUpdated";
NSString *const CCNPushNotificationChannelListenerCountUpdated = @"CCNPushNotificationChannelListenerCountUpdated";


// Internal Notifications
NSString *const CCNUserUpdatedNotification                     = @"CCNUserUpdatedNotification";
NSString *const CCNChannelSubscriptionUpdatedNotification      = @"CCNChannelSubscriptionUpdatedNotification";

NSString *const CCNLogInSuccessNotification                    = @"CCNLogInSuccessNotification";
NSString *const CCNLogInFailureNotification                    = @"CCNLogInFailureNotification";
NSString *const CCNSignUpSuccessNotification                   = @"CCNSignUpSuccessNotification";
NSString *const CCNSignUpFailureNotification                   = @"CCNSignUpFailureNotification";
NSString *const CCNLogOutNotification                          = @"CCNLogOutNotification";


// Parse Notifications
NSString *const CCNParseRealtimeNotifications                       = @"realtimeNotifications";


// NSUserDefaults
NSString *const CCNCurrentAppearance                       = @"CCNCurrentAppearance";


// Player
NSString *const CCNPlayerDidStartPlayingNotification       = @"CCNPlayerDidStartPlayingNotification";
NSString *const CCNPlayerDidChangedChannelNotification     = @"CCNPlayerDidChangedChannelNotification";
NSString *const CCNPlayerDidPausePlayingNotification       = @"CCNPlayerDidPausePlayingNotification";
NSString *const CCNPlayerDidStopPlayingNotification        = @"CCNPlayerDidStopPlayingNotification";
NSString *const CCNPlayerDidResumePlayingNotification      = @"CCNPlayerDidResumePlayingNotification";
NSString *const CCNPlayerErrorPlayingNotification          = @"CCNPlayerErrorPlayingNotification";
NSString *const CCNSearchViewShouldAppearNotification      = @"CCNSearchViewShouldAppearNotification";
NSString *const CCNSearchViewShouldDisappearNotification   = @"CCNSearchViewShouldDisappearNotification";


// KVO KeyPath's
NSString *const kChannelKeyPath                            = @"channel";
NSString *const kChannelsKeyPath                           = @"channels";
NSString *const kUserKeyPath                               = @"user";


// userInfo Dictionary Keys
NSString *const kUserInfoPlayingChannelKey                 = @"playingChannel";
NSString *const kUserInfoReplacedChannelKey                = @"replacedChannel";

NSString *const kUserInfoChannelStateId                    = @"channelId";
NSString *const kUserInfoChannelStateOld                   = @"oldState";
NSString *const kUserInfoChannelStateNew                   = @"newState";


// main windiw toolbar item identifiers
NSString *const kCCNChannelFilterSegmentControlIdentifier = @"ChannelFilterSegmentControlIdentifier";
NSString *const kCCNToolbarLoginButtonIdentifier = @"ToolbarLoginButtonIdentifier";

