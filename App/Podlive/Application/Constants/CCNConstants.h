//
//  Created by Frank Gregor on 21/02/2017.
//  Copyright © 2017 cocoa:naut. All rights reserved.
//

// Picks which half of Parse.plist the app talks to: 1 is the staging server, 0 is production.
// Anything that ships is built with 0.
#define TESTSERVER 0

/**
 The shape the round things in the interface are drawn in: the avatar, the podcast covers and the
 buttons in the title bar.
 */
typedef NS_ENUM(NSInteger, CCNInterfaceShape) {
    CCNInterfaceShapeCircled = 0,
    CCNInterfaceShapeSquircled = 1
};

/**
 The corner radius `shape` asks for on something `edgeLength` points across.

 Circled means half the edge, so a square comes out a circle. Squircled keeps a corner that reads as a
 rounded square at any size, which is why it is a share of the edge rather than a fixed number.

 @param shape      Which of the two the interface is set to.
 @param edgeLength The shorter edge of what is being drawn.
 @return The radius, in points.
 */
FOUNDATION_EXPORT CGFloat CCNCornerRadiusForShape(CCNInterfaceShape shape, CGFloat edgeLength);

/// Posted when the interface shape changes, so anything drawing itself in it redraws.
FOUNDATION_EXPORT NSString *const CCNDidChangeInterfaceShapeNotification;

@interface CCNConstants : NSObject

// Parse Data
+ (NSString *)parseApplicationId;
+ (NSString *)parseClientKey;
+ (NSString *)parseServerUrl;

@end



// Autolayout
FOUNDATION_EXPORT const CGFloat kOuterEdgeMargin;
FOUNDATION_EXPORT const CGFloat kInnerEdgeMargin;
FOUNDATION_EXPORT const CGFloat kInnerEdgeDoubleMargin;

// The rounding shared by grid items, their cover art and the detail view. They sit next to each
// other on screen, so a value that differs between them is visible as a mismatch.
FOUNDATION_EXPORT const CGFloat kCCNCornerRadius;

// The size every SF Symbol in a toolbar is drawn at, in the main window and in Preferences alike.
FOUNDATION_EXPORT const CGFloat kCCNToolbarSymbolPointSize;

// The star in a grid item's overlay, which sits in a smaller button than a toolbar item.
FOUNDATION_EXPORT const CGFloat kCCNSubscribeSymbolPointSize;

// How thick the rim round that symbol is.
FOUNDATION_EXPORT const CGFloat kCCNSubscribeOutlineWidth;

// The small mark beside a subscribed podcast's name.
FOUNDATION_EXPORT const CGFloat kCCNSubscribeBadgePointSize;

// Notifications
FOUNDATION_EXPORT NSString *const CCNUserUpdatedNotification;
FOUNDATION_EXPORT NSString *const CCNPushNotificationChannelStateUpdated;
FOUNDATION_EXPORT NSString *const CCNChannelSubscriptionUpdatedNotification;
FOUNDATION_EXPORT NSString *const CCNPushNotificationChannelListenerCountUpdated;

FOUNDATION_EXPORT NSString *const CCNLogInSuccessNotification;
FOUNDATION_EXPORT NSString *const CCNLogInFailureNotification;
FOUNDATION_EXPORT NSString *const CCNSignUpSuccessNotification;
FOUNDATION_EXPORT NSString *const CCNSignUpFailureNotification;
FOUNDATION_EXPORT NSString *const CCNLogOutNotification;

// Posted once a session the server had rejected has been replaced by a working one. Anything that
// failed whilst the old one was in place is worth trying again.
FOUNDATION_EXPORT NSString *const CCNUserSessionRecoveredNotification;


// Parse Notifications
FOUNDATION_EXPORT NSString *const CCNParseRealtimeNotifications;


// NSUserDefaults


// Player
// All five carry a nil object. The channel they are about sits in the userInfo dictionary under
// kUserInfoPlayingChannelKey, and a channel change additionally carries the one it replaced under
// kUserInfoReplacedChannelKey.
FOUNDATION_EXPORT NSString *const CCNPlayerDidStartPlayingNotification;
FOUNDATION_EXPORT NSString *const CCNPlayerDidChangedChannelNotification;
FOUNDATION_EXPORT NSString *const CCNPlayerDidPausePlayingNotification;
FOUNDATION_EXPORT NSString *const CCNPlayerDidStopPlayingNotification;
FOUNDATION_EXPORT NSString *const CCNPlayerDidResumePlayingNotification;

// Posted when a channel cannot be played at all, with the channel under kUserInfoPlayingChannelKey.
FOUNDATION_EXPORT NSString *const CCNPlayerErrorPlayingNotification;

typedef NS_ENUM(NSInteger, CCNPlayerVolumeLevelPersistenceBehaviour) {
    CCNPlayerVolumeLevelPersistenceBehaviourGlobal,
    CCNPlayerVolumeLevelPersistenceBehaviourPerChannel                      // this default value
};


// Parse field names
FOUNDATION_EXPORT NSString *const kChannelsKeyPath;
FOUNDATION_EXPORT NSString *const kUserKeyPath;


// userInfo Dictionary Keys
FOUNDATION_EXPORT NSString *const kUserInfoPlayingChannelKey;
FOUNDATION_EXPORT NSString *const kUserInfoReplacedChannelKey;

// The identifier of the channel an update is about, and its listener count. A push payload names
// them the same way, so a notification built from either source reads alike.
FOUNDATION_EXPORT NSString *const kUserInfoChannelIdKey;
FOUNDATION_EXPORT NSString *const kUserInfoListenerCountKey;


// main windiw toolbar item identifiers
FOUNDATION_EXPORT NSString *const kCCNChannelFilterIdentifier;
FOUNDATION_EXPORT NSString *const kCCNToolbarLoginButtonIdentifier;
