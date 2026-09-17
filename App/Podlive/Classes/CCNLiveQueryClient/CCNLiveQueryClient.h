//
//  Created by Frank Gregor on 17.09.26.
//  Copyright © 2026 cocoa:naut. All rights reserved.
//

NS_ASSUME_NONNULL_BEGIN

/** What happened to an object that a subscription watches. */
typedef NS_ENUM(NSInteger, CCNLiveQueryEvent) {
    /** An object was created and matches the subscription. */
    CCNLiveQueryEventCreate,
    /** An existing object changed so that it now matches the subscription. */
    CCNLiveQueryEventEnter,
    /** An object that matches the subscription changed. */
    CCNLiveQueryEventUpdate,
    /** An object changed so that it no longer matches the subscription. */
    CCNLiveQueryEventLeave,
    /** An object that matched the subscription was deleted. */
    CCNLiveQueryEventDelete
};

/**
 Called on the main queue whenever the server reports a change.

 @param event  What happened to the object.
 @param object The object as the server sent it, in Parse's JSON shape. It carries at least
               `objectId`, `className`, `createdAt` and `updatedAt`, plus the fields of the class.
 */
typedef void (^CCNLiveQueryEventHandler)(CCNLiveQueryEvent event, NSDictionary<NSString *, id> *object);


/**
 A Parse LiveQuery client: a WebSocket to the Parse server that reports changes to matching objects as
 they happen.

 This replaces the silent push notifications the app used to rely on for live updates. APNs treats a
 background push as something it may delay or drop at its own discretion, which is fine for waking an
 app and useless for keeping a list current whilst somebody watches it.

 The client is written against NSURLSessionWebSocketTask rather than the ParseLiveQuery framework.
 That framework is Swift and brings its own WebSocket dependency, and this project builds Parse and
 Bolts from a script because its Carthage graph no longer resolves, so another framework in that chain
 costs more than the protocol it would hide. The protocol is a handful of JSON messages and is
 specified at
 https://github.com/parse-community/parse-server/wiki/Parse-LiveQuery-Protocol-Specification.

 Subscriptions survive a dropped connection: the client reconnects on its own and sends every
 subscription again, so callers subscribe once and are not told about the connection at all.
 */
@interface CCNLiveQueryClient : NSObject

+ (instancetype)sharedClient;

/** YES whilst the socket is open and the server has acknowledged the connect message. */
@property (nonatomic, readonly, getter=isConnected) BOOL connected;

/**
 Opens the connection, or does nothing when one is already open or on its way.

 Subscriptions may be registered before this is called; they are sent as soon as the server answers.
 */
- (void)connect;

/** Closes the connection and stops reconnecting. Registered subscriptions are kept. */
- (void)disconnect;

/**
 Watches every object of `className` that matches `whereClause`.

 @param className   The Parse class to watch, for example `Channel`.
 @param whereClause A Parse query constraint, or nil to watch every object of the class. The keys are
                    the same ones a REST query takes, so `@{ @"isEnabled": @(YES) }` watches the
                    enabled objects and reports an object switching that flag as enter or leave.
 @param handler     Called on the main queue for every change. Held for as long as the subscription
                    lives, which is until -disconnect, so it must not capture its owner strongly.
 */
- (void)subscribeToClassName:(NSString *)className
                       where:(nullable NSDictionary<NSString *, id> *)whereClause
                     handler:(CCNLiveQueryEventHandler)handler;

@end

NS_ASSUME_NONNULL_END
