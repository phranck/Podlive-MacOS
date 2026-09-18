//
//  Created by Frank Gregor on 21/02/2017.
//  Copyright © 2017 cocoa:naut. All rights reserved.
//

// Picks which half of Parse.plist the app talks to: 1 is the staging server, 0 is production.
// Anything that ships is built with 0.
#define TESTSERVER 0

// How many podcasts may stand in a row at the very most. The window's greatest width follows from this
// and from the grid's own measurements, so widening the app is a matter of this one number.
#define MAX_WINDOW_WIDTH_IN_GRIDITEMS 7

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

/**
 Where Podlive shows itself on the Mac.

 The Dock and the menu bar are two separate places to be reached from, and an installation that has
 said nothing is in both.
 */
typedef NS_ENUM(NSInteger, CCNApplicationPresence) {
    CCNApplicationPresenceDock = 0,
    CCNApplicationPresenceMenuBar = 1,
    CCNApplicationPresenceBoth = 2
};

/**
 Where the player takes its colour from.

 None leaves the bar the way it has always looked. Dynamic reads it off the cover of whatever is
 playing, and System takes the accent colour set in System Settings.
 */
typedef NS_ENUM(NSInteger, CCNPlayerTintMode) {
    CCNPlayerTintModeNone = 0,
    CCNPlayerTintModeDynamic = 1,
    CCNPlayerTintModeSystem = 2
};

/// Posted when the interface shape changes, so anything drawing itself in it redraws.
FOUNDATION_EXPORT NSString *const CCNDidChangeInterfaceShapeNotification;

/// Posted when Podlive is asked to show itself somewhere else, which the application delegate answers.
FOUNDATION_EXPORT NSString *const CCNDidChangeApplicationPresenceNotification;

/// Posted when the greyscale setting changes, so every view that follows the window's state re-reads it.
FOUNDATION_EXPORT NSString *const CCNDidChangeDesaturationSettingNotification;

/**
 How an analyser draws its bands.

 From the floor, which is how a level meter is usually read, or from a line through the middle in both
 directions, which fills the height it has whether the sound is loud or quiet.
 */
typedef NS_ENUM(NSInteger, CCNSpectrumStyle) {
    CCNSpectrumStyleFromTheFloor = 0,
    CCNSpectrumStyleFromTheMiddle = 1
};

/// Posted when the analyser is asked to draw its bands the other way, which is a click on it.
FOUNDATION_EXPORT NSString *const CCNDidChangeSpectrumStyleNotification;

/// Posted when the analyser is switched on or off, so the player picks it up whilst it is playing.
FOUNDATION_EXPORT NSString *const CCNDidChangeSpectrumSettingNotification;

/// Posted when the player is told to take its colour from somewhere else.
FOUNDATION_EXPORT NSString *const CCNDidChangePlayerTintSettingNotification;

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

// What the grid keeps between its items and the window's edge, the same on every side.
FOUNDATION_EXPORT const CGFloat kCCNGridEdgePadding;

// The rounding for anything that is not up against the window's edge, such as the cover art inside
// the detail panel. What sits against the edge takes CCNGridItemCornerRadius below instead.
FOUNDATION_EXPORT const CGFloat kCCNCornerRadius;

/**
 The corner radius the system has given `window`, in points.

 AppKit answers this only from macOS 27, through -effectiveCornerRadii. There is nothing to ask on the
 versions before it, so each of those carries a figure measured on it instead.

 @param window The window to ask, which may be nil before a view has one.
 @return The radius in points.
 */
FOUNDATION_EXPORT CGFloat CCNWindowCornerRadius(NSWindow *window);

/**
 The rounding a grid item takes, which is the window's own corner less the distance the grid keeps
 from it. That is what holds the gap between the two curves the same the whole way round.

 @param window The window the item is in, which may be nil before it has one.
 @return The radius in points, never below zero.
 */
FOUNDATION_EXPORT CGFloat CCNGridItemCornerRadius(NSWindow *window);

// The size every SF Symbol in a toolbar is drawn at, in the main window and in Preferences alike.
FOUNDATION_EXPORT const CGFloat kCCNToolbarSymbolPointSize;

// Everything in the title bar stands this tall: the filter, the search button and the avatar. One
// height is what makes the bar read as a row of controls rather than as three things beside each other.
FOUNDATION_EXPORT const CGFloat kCCNToolbarItemHeight;

// How tall the mark inside those controls is drawn, the mark rather than the picture around it. Asked
// for as a height rather than a point size, because two symbols at one point size come out different
// sizes on screen.
FOUNDATION_EXPORT const CGFloat kCCNToolbarSymbolInkHeight;

// The thumb in a grid item's overlay, which sits in a smaller button than a toolbar item.
FOUNDATION_EXPORT const CGFloat kCCNSubscribeSymbolPointSize;

// How thick the rim round that symbol is.
FOUNDATION_EXPORT const CGFloat kCCNSubscribeOutlineWidth;

// The same mark on the top right corner of a subscribed podcast's cover, where it has to stay small
// enough to leave the artwork readable.
FOUNDATION_EXPORT const CGFloat kCCNSubscribeBadgePointSize;

// The ring of window backdrop around that badge, which is what cuts the cover away beneath it so the
// mark sits in a hole rather than on top of the artwork.
FOUNDATION_EXPORT const CGFloat kCCNSubscribeBadgeRingWidth;

// How far that badge stands outside the cover on the two edges it sits on. Its middle goes on the
// corner and it is then brought back in by its radius less one and a half ring widths, which leaves
// this much over the artwork whatever size the badge is.
FOUNDATION_EXPORT const CGFloat kCCNSubscribeBadgeOverhang;

/**
 How far the grid is clipped from the window's edge, which is less than the distance the covers keep.

 The difference is the badge's overhang: the covers stand where kCCNGridEdgePadding puts them, and the
 badge on the last column reaches past them into the rest. Were the grid clipped at the covers, that
 badge would be sliced down its right side.
 */
FOUNDATION_EXPORT const CGFloat kCCNGridClipInset;

/**
 The rounding the grid's clip takes, which is the window's own corner less the distance that clip
 keeps from it.

 @param window The window the grid is in, which may be nil before it has one.
 @return The radius in points, never below zero.
 */
FOUNDATION_EXPORT CGFloat CCNGridClipCornerRadius(NSWindow *window);


// Motion
//
// Everything that arrives in this window travels on one spring, and everything that leaves falls away
// on one curve: the player bar, the search field in the title bar, the mark on a subscribed cover and
// the panel a podcast opens into.

/** How long a departure takes. */
FOUNDATION_EXPORT const NSTimeInterval kCCNDepartureDuration;

/** How long an arrival takes, from setting off to standing still after its second bounce. */
FOUNDATION_EXPORT const NSTimeInterval kCCNArrivalDuration;

/**
 How far an arrival still has to go at a given moment.

 @param elapsed Seconds since the arrival began.
 @return The share of the distance left to travel. Starts at 1, goes past 0 twice where it bounces, and
         ends at 0 after kCCNArrivalDuration.
 */
FOUNDATION_EXPORT CGFloat CCNArrivalRemainder(NSTimeInterval elapsed);

/**
 That same curve as a list, for Core Animation, which animates keyframes but knows no curve of this
 shape. Anything that steps its own value asks CCNArrivalRemainder instead.

 @param count How many samples, evenly spaced over kCCNArrivalDuration. At least two.
 @return One remainder per sample, the first 1 and the last 0.
 */
FOUNDATION_EXPORT NSArray<NSNumber *> *CCNArrivalRemainderSamples(NSUInteger count);

/** The curve a departure falls on, for anything Core Animation animates by itself. */
FOUNDATION_EXPORT CAMediaTimingFunction *CCNDepartureCurve(void);

/** The curve a movement settles on, for anything Core Animation animates by itself. */
FOUNDATION_EXPORT CAMediaTimingFunction *CCNSettlingCurve(void);

/**
 The same curve solved here, for anything stepped by hand.

 @param elapsed Seconds since the departure began.
 @return How much of the distance has been covered, from 0 to 1.
 */
FOUNDATION_EXPORT CGFloat CCNDepartureProgress(NSTimeInterval elapsed);

/**
 A movement that sets off at once and settles into its place, solved for anything stepped by hand.

 For something that closes over what has left rather than leaving itself: a grid taking back the room
 a section gave up has arrived when it stops, so it slows into that rather than accelerating out of it.

 @param elapsed  Seconds since the movement began.
 @param duration How long it takes.
 @return How much of the distance has been covered, from 0 to 1.
 */
FOUNDATION_EXPORT CGFloat CCNSettlingProgress(NSTimeInterval elapsed, NSTimeInterval duration);

/**
 The spring something pops in on: out of its own middle, a quarter past its size, and back.

 Core Animation solves a spring for itself on the way in and offers no way to ask it what it did, so the
 path is worked out here. That is what makes it reversible, and going out is the same journey read from
 the far end.

 @param size      How big the thing is when it has arrived, which is what turns a difference in scale
                  into one on screen and decides where the travel is cut short.
 @param appearing Whether it is coming in or going out.
 @return A keyframe animation on `transform`, ready to be added to a layer. It holds its last value, so
         whoever adds it puts the layer where it belongs afterwards.
 */
FOUNDATION_EXPORT CAKeyframeAnimation *CCNPopAnimation(NSSize size, BOOL appearing);

/// What a grid item's growing or shrinking is held under, so it can be taken off again from either end.
FOUNDATION_EXPORT NSString *const kCCNGridItemPopAnimationKey;

/**
 A scale about the middle of something this size.

 Scaling a layer-backed view is done in the transform rather than by moving the layer's anchor, which
 AppKit positions the layer by and would shift the view by half its size.

 @param size  How big the thing is.
 @param scale What to multiply it by.
 @return The transform, ready to be put on a layer.
 */
FOUNDATION_EXPORT CATransform3D CCNScaleAboutCentre(NSSize size, CGFloat scale);


// Notifications
FOUNDATION_EXPORT NSString *const CCNUserUpdatedNotification;
FOUNDATION_EXPORT NSString *const CCNPushNotificationChannelStateUpdated;
FOUNDATION_EXPORT NSString *const CCNChannelSubscriptionUpdatedNotification;

/// Posted when a podcast gains or loses a follower, with its identifier and the new count.
FOUNDATION_EXPORT NSString *const CCNChannelFollowerCountUpdatedNotification;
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
FOUNDATION_EXPORT NSString *const kUserInfoFollowerCountKey;


// main window toolbar item identifiers
FOUNDATION_EXPORT NSString *const kCCNChannelFilterIdentifier;
FOUNDATION_EXPORT NSString *const kCCNToolbarSearchFieldIdentifier;
FOUNDATION_EXPORT NSString *const kCCNToolbarLoginButtonIdentifier;
