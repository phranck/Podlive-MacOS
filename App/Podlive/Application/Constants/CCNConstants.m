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

// A squircle keeps this share of its shorter edge as its corner, which is close to what macOS uses for
// an application icon and reads the same whatever size it is drawn at.
static const CGFloat kSquircleRadiusRatio = 0.225;

NSString *const CCNDidChangeInterfaceShapeNotification = @"CCNDidChangeInterfaceShapeNotification";
NSString *const CCNDidChangeDesaturationSettingNotification = @"CCNDidChangeDesaturationSettingNotification";
NSString *const CCNDidChangeSpectrumSettingNotification = @"CCNDidChangeSpectrumSettingNotification";

CGFloat CCNCornerRadiusForShape(CCNInterfaceShape shape, CGFloat edgeLength) {
    return (shape == CCNInterfaceShapeCircled ? edgeLength / 2 : edgeLength * kSquircleRadiusRatio);
}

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

#define kWindowCornerRadiusOnTwentySeven 16.0
#define kGridEdgePadding                 10.0
#define kSubscribeBadgeRingWidth         4.0
#define kSubscribeBadgeOverhang          (1.5 * kSubscribeBadgeRingWidth)

const CGFloat kCCNGridEdgePadding    = kGridEdgePadding;
const CGFloat kCCNGridClipInset      = kGridEdgePadding - kSubscribeBadgeOverhang;
const CGFloat kCCNCornerRadius       = kWindowCornerRadiusOnTwentySeven - kGridEdgePadding;

// AppKit answers for itself from macOS 27. The two figures below are for the versions that cannot be
// asked and have to be read off a machine running each of them.
//
// TODO: replace the macOS 26 figure with what a machine running it reports.
static const CGFloat kWindowCornerRadiusOnTwentySix   = kWindowCornerRadiusOnTwentySeven;

// Read on macOS 15.7.7 (build 24G720) through -[NSWindow _cornerRadius], and the same for a plain
// window, one with a toolbar and one with a unified toolbar. That private reading is what the public
// API returns to the point on macOS 27, which is the one version where the two can be held against
// each other, so it is taken as the figure here.
static const CGFloat kWindowCornerRadiusOnFifteen     = 12.0;

CGFloat CCNWindowCornerRadius(NSWindow *window) {
    if (@available(macOS 27.0, *)) {
        NSView *themeFrame = ((NSView *)window.contentView).superview;
        NSViewCornerRadii *radii = themeFrame.effectiveCornerRadii;
        if (radii) {
            return radii.topLeft;
        }
    }

    if (@available(macOS 26.0, *)) {
        return kWindowCornerRadiusOnTwentySix;
    }

    return kWindowCornerRadiusOnFifteen;
}

// A nested corner is the outer one less the distance to it. Clamped, because an element further in
// than the radius sits past the curve altogether and is square.
CGFloat CCNGridItemCornerRadius(NSWindow *window) {
    return MAX(CCNWindowCornerRadius(window) - kCCNGridEdgePadding, 0.0);
}

CGFloat CCNGridClipCornerRadius(NSWindow *window) {
    return MAX(CCNWindowCornerRadius(window) - kCCNGridClipInset, 0.0);
}


// MARK: - Motion

// Where an arrival turns round, as a share of the distance it has left to go. It carries an eighth of
// that distance past where it stops, comes back half as far short, carries past again by half of that
// and settles, which is two bounces the eye can follow.
//
// Written out rather than solved from a spring, because a spring ties the two together: its bounces
// fade by one fixed ratio, so a second one big enough to see costs a first one three times this size.
static const CGFloat kArrivalTurningPoints[] = { 1.0, -0.12, 0.06, -0.03, 0.0 };

// How long the arrival takes to get from one of those points to the next.
#define kArrivalTurnDuration 0.16
#define kArrivalTurnCount    4

_Static_assert(sizeof(kArrivalTurningPoints) / sizeof(CGFloat) == kArrivalTurnCount + 1,
               "Every turn of the arrival goes from one point to the next, so there is one more point than there are turns");

const NSTimeInterval kCCNArrivalDuration = kArrivalTurnDuration * kArrivalTurnCount;

// Leaving is quicker and accelerates towards the end, harder than gravity would take it: an eighth of
// the distance in the first half of the time, against the quarter a dropped thing covers.
const NSTimeInterval kCCNDepartureDuration = 0.30;

// Stated once, because the curve is both handed to Core Animation and solved below, and the two have
// to be the same curve. Both control points sit on zero, which is what makes it start at a standstill.
#define kDepartureCurveFirstX  0.32
#define kDepartureCurveSecondX 0.67

// The other way about: both points sit on one, which is what makes a movement set off at full speed
// and ease to a stop. Stated once for the same reason.
#define kSettlingCurveFirstX  0.33
#define kSettlingCurveSecondX 0.68

// How many times the departure curve is halved to find the parameter belonging to a moment in time.
// Twenty brings the error below a millionth, which is far under a point of travel.
static const NSUInteger kDepartureCurveRefinements = 20;

CGFloat CCNArrivalRemainder(NSTimeInterval elapsed) {
    let position = MIN(MAX(elapsed / kArrivalTurnDuration, 0.0), (double)kArrivalTurnCount);
    let turn = (NSUInteger)MIN(floor(position), (double)(kArrivalTurnCount - 1));
    let progress = position - turn;

    let from = kArrivalTurningPoints[turn];
    let to = kArrivalTurningPoints[turn + 1];

    // Half a cosine from one point to the next, which leaves the curve standing still at every turn,
    // the way anything that reverses direction does.
    return ((from + to) / 2) + (((from - to) / 2) * cos(M_PI * progress));
}

NSArray<NSNumber *> *CCNArrivalRemainderSamples(NSUInteger count) {
    let samples = [NSMutableArray arrayWithCapacity:count];

    for (NSUInteger index = 0; index < count; index++) {
        [samples addObject:@(CCNArrivalRemainder(kCCNArrivalDuration * index / (count - 1)))];
    }

    return samples;
}

CAMediaTimingFunction *CCNDepartureCurve(void) {
    return [CAMediaTimingFunction functionWithControlPoints:kDepartureCurveFirstX :0.0 :kDepartureCurveSecondX :0.0];
}

CAMediaTimingFunction *CCNSettlingCurve(void) {
    return [CAMediaTimingFunction functionWithControlPoints:kSettlingCurveFirstX :1.0 :kSettlingCurveSecondX :1.0];
}

// One axis of a cubic Bézier that starts at zero and ends at one, which is the shape a timing function
// has. The middle two points carry the curve; the outer two are fixed.
static CGFloat CCNBezierAxis(CGFloat parameter, CGFloat first, CGFloat second) {
    let inverse = 1.0 - parameter;

    return (3.0 * inverse * inverse * parameter * first)
         + (3.0 * inverse * parameter * parameter * second)
         + (parameter * parameter * parameter);
}

// A timing function is a curve through time, not a function of it, so the parameter belonging to a
// moment has to be found before the value at that moment can be read. The curve rises without ever
// falling, so halving the interval finds it, and needs no derivative to go wrong at the flat ends.
static CGFloat CCNBezierProgress(CGFloat fraction, CGFloat firstX, CGFloat firstY, CGFloat secondX, CGFloat secondY) {
    CGFloat lower = 0.0;
    CGFloat upper = 1.0;
    for (NSUInteger refinement = 0; refinement < kDepartureCurveRefinements; refinement++) {
        let middle = (lower + upper) / 2;
        if (CCNBezierAxis(middle, firstX, secondX) < fraction) {
            lower = middle;
        }
        else {
            upper = middle;
        }
    }

    return CCNBezierAxis((lower + upper) / 2, firstY, secondY);
}

CGFloat CCNDepartureProgress(NSTimeInterval elapsed) {
    let fraction = MIN(MAX(elapsed / kCCNDepartureDuration, 0.0), 1.0);

    return CCNBezierProgress(fraction, kDepartureCurveFirstX, 0.0, kDepartureCurveSecondX, 0.0);
}

CGFloat CCNSettlingProgress(NSTimeInterval elapsed, NSTimeInterval duration) {
    let fraction = (duration > 0.0 ? MIN(MAX(elapsed / duration, 0.0), 1.0) : 1.0);

    return CCNBezierProgress(fraction, kSettlingCurveFirstX, 1.0, kSettlingCurveSecondX, 1.0);
}
const CGFloat kCCNToolbarSymbolPointSize = 16.0;
const CGFloat kCCNToolbarItemHeight        = 34.0;
const CGFloat kCCNToolbarSymbolInkHeight   = 22.0;
const CGFloat kCCNSubscribeSymbolPointSize = 32.0;
const CGFloat kCCNSubscribeOutlineWidth    = 2.0;
const CGFloat kCCNSubscribeBadgePointSize  = 22.0;
const CGFloat kCCNSubscribeBadgeRingWidth  = kSubscribeBadgeRingWidth;
const CGFloat kCCNSubscribeBadgeOverhang   = kSubscribeBadgeOverhang;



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
NSString *const CCNUserSessionRecoveredNotification          = @"CCNUserSessionRecoveredNotification";


// Parse Notifications
NSString *const CCNParseRealtimeNotifications                       = @"realtimeNotifications";


// NSUserDefaults


// Player
NSString *const CCNPlayerDidStartPlayingNotification       = @"CCNPlayerDidStartPlayingNotification";
NSString *const CCNPlayerDidChangedChannelNotification     = @"CCNPlayerDidChangedChannelNotification";
NSString *const CCNPlayerDidPausePlayingNotification       = @"CCNPlayerDidPausePlayingNotification";
NSString *const CCNPlayerDidStopPlayingNotification        = @"CCNPlayerDidStopPlayingNotification";
NSString *const CCNPlayerDidResumePlayingNotification      = @"CCNPlayerDidResumePlayingNotification";
NSString *const CCNPlayerErrorPlayingNotification          = @"CCNPlayerErrorPlayingNotification";


// Parse field names
NSString *const kChannelsKeyPath                           = @"channels";
NSString *const kUserKeyPath                               = @"user";


// userInfo Dictionary Keys
NSString *const kUserInfoPlayingChannelKey                 = @"playingChannel";
NSString *const kUserInfoReplacedChannelKey                = @"replacedChannel";

NSString *const kUserInfoChannelIdKey                      = @"channelId";
NSString *const kUserInfoListenerCountKey                  = @"listenerCount";


// main window toolbar item identifiers
NSString *const kCCNChannelFilterIdentifier      = @"ChannelFilterIdentifier";
NSString *const kCCNToolbarSearchFieldIdentifier = @"ToolbarSearchFieldIdentifier";
NSString *const kCCNToolbarLoginButtonIdentifier = @"ToolbarLoginButtonIdentifier";

