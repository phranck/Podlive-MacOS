//
//  Created by Frank Gregor on 21.09.26.
//  Copyright © 2026 cocoa:naut. All rights reserved.
//

#import "LWAirPlayBrowser.h"
#import "LWAirPlayReceiver.h"

#import "PlayableAirplay.h"

// Everything to do with the C library stops in this file. The rest of Podlive sees
// LWAirPlayReceiver and the two methods in the header, which is what keeps the library swappable.

/**
 What the C discovery is given as its context.

 It cannot be the browser itself. The context has to stay alive for as long as the discovery holds
 it, and retaining the browser from there would mean the browser never deallocates and so never
 stops. A channel holding a weak reference settles both: the discovery keeps the channel alive, and
 the reference through it is nil once the browser has gone.
 */
@interface LWAirPlayBrowserChannel : NSObject
@property (nonatomic, weak) LWAirPlayBrowser *browser;
@end

@implementation LWAirPlayBrowserChannel
@end


// Every name this machine answers to, lowercased. Read once: the lookup behind it asks the network
// and this is consulted on every browse, of which there are several in the first seconds.
static NSSet<NSString *> *LWNamesOfThisMachine(void) {
    static NSSet *names;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        let found = NSMutableSet.new;
        for (NSString *name in NSHost.currentHost.names) {
            [found addObject:name.lowercaseString];
        }
        names = [found copy];
    });

    return names;
}


// Why a browse could not be started, in words rather than in a number.
static NSString *LWAirPlayBrowserDescribeProblem(PADiscoveryProblem problem) {
    switch (problem) {
        case PADiscoveryProblemRefused:
            return @"this application is not allowed to look at the local network";

        case PADiscoveryProblemNoResponder:
            return @"no mDNS responder this application can reach, which on macOS means it was not "
                    "allowed to reach the one that is running";

        case PADiscoveryProblemFailed:
            return @"the responder refused for a reason nothing here can act on";

        case PADiscoveryProblemNone:
            return @"no reason was given";
    }
}


@interface LWAirPlayBrowser ()
@property (nonatomic, assign) PADiscovery *discovery;
@property (nonatomic, assign) void *channelContext;
@property (nonatomic, strong) NSArray<LWAirPlayReceiver *> *receivers;
- (void)adoptReceivers:(NSArray<LWAirPlayReceiver *> *)receivers;
@end


// Called on the discovery's own thread, so the work here is the conversion and nothing else.
static void LWAirPlayBrowserFoundReceivers(void *context, const PAReceiver *found, size_t count) {
    if (!context) return;

    let channel = (__bridge LWAirPlayBrowserChannel *)context;
    let receivers = [NSMutableArray arrayWithCapacity:count];

    for (size_t index = 0; index < count; index++) {
        // Fixed C buffers, and this is where they stop being that.
        let receiver = [[LWAirPlayReceiver alloc] initWithIdentifier:[NSString stringWithUTF8String:found[index].id]
                                                                name:[NSString stringWithUTF8String:found[index].name]
                                                                host:[NSString stringWithUTF8String:found[index].host]
                                                                port:found[index].port
                                                               model:[NSString stringWithUTF8String:found[index].model]];
        [receivers addObject:receiver];
    }

    dispatch_async(dispatch_get_main_queue(), ^{
        [channel.browser adoptReceivers:receivers];
    });
}


@implementation LWAirPlayBrowser

- (instancetype)init {
    self = [super init];
    if (!self) return nil;

    _receivers = @[];

    return self;
}

- (void)dealloc {
    [self stop];
}

// MARK: - Custom Accessors

- (BOOL)isBrowsing {
    return self.discovery != NULL;
}

// MARK: - Browsing

- (void)start {
    if (self.discovery) return;

    let channel = LWAirPlayBrowserChannel.new;
    channel.browser = self;

    // Handed to C, which now owns it. The matching release is in -stop.
    _channelContext = (__bridge_retained void *)channel;

    PADiscoveryProblem problem = PADiscoveryProblemNone;
    int32_t code = 0;
    _discovery = pa_discovery_start(LWAirPlayBrowserFoundReceivers, _channelContext, &problem, &code);

    if (!_discovery) {
        // Worth a line, because the two likely reasons want opposite answers and neither is visible
        // from an empty list. On macOS a responder is always running, so being unable to reach one
        // says this application was refused the local network rather than that none is there.
        LWLogError(@"the AirPlay browse did not start: %@ (%d)",
                   LWAirPlayBrowserDescribeProblem(problem), code);

        CFRelease(_channelContext);
        _channelContext = NULL;
    }
}

- (void)stop {
    if (!self.discovery) return;

    // Returns once the browse thread has finished, so no handler is in flight afterwards.
    pa_discovery_stop(self.discovery);
    _discovery = NULL;

    if (_channelContext) {
        CFRelease(_channelContext);
        _channelContext = NULL;
    }
}

// MARK: - Private

- (void)adoptReceivers:(NSArray<LWAirPlayReceiver *> *)receivers {
    // A browse that arrived after -stop is one nobody asked for any more.
    if (!self.discovery) return;

    self.receivers = [self withoutThisMachine:receivers];

    if (self.receiversChangedHandler) {
        self.receiversChangedHandler(self.receivers);
    }
}

/**
 The same set without this machine in it.

 A Mac with AirPlay receiving switched on advertises itself like any other speaker, so it turns up in
 its own browse. Sending a podcast from here to here is not something anybody wants, and the list
 already carries this Mac as its first row, so it would be there twice under two different names.

 Matched on the host name, because that is what the machine publishes about itself and what the
 browse reports back. The identifier would work too and is a hardware address, which is harder to
 compare and no more certain.
 */
- (NSArray<LWAirPlayReceiver *> *)withoutThisMachine:(NSArray<LWAirPlayReceiver *> *)receivers {
    let mine = LWNamesOfThisMachine();

    return [receivers filteredArrayUsingPredicate:
            [NSPredicate predicateWithBlock:^BOOL(LWAirPlayReceiver *receiver, NSDictionary *bindings) {
        let host = ([receiver.host hasSuffix:@"."]
                    ? [receiver.host substringToIndex:receiver.host.length - 1]
                    : receiver.host);

        return ![mine containsObject:host.lowercaseString];
    }]];
}

@end
