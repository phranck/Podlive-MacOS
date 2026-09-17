//
//  Created by Frank Gregor on 21/04/2017.
//  Copyright © 2017 cocoa:naut. All rights reserved.
//

#import "CCNChannel+Convenience.h"

// Returned wherever a state or backend value falls outside its enum, so callers get a printable
// string rather than an out-of-bounds index.
static NSString *const kCCNUndefinedString = @"undefined";

@implementation CCNChannel (Convenience)

// The position in this array is the raw value of CCNChannelState, so an entry that has no enum case
// shifts everything behind it onto the wrong state.
+ (NSArray *)channelStates {
    static NSArray *_channelStates = nil;
    if (!_channelStates) {
        _channelStates = @[ @"preshow", @"live", @"postshow", @"offline", @"online", @"break", @"test" ];
    }
    return _channelStates;
}

+ (CCNChannelState)channelStateForStateString:(NSString *_Nonnull)stateString {
    var _state = CCNChannelStateUndefined;
    for (NSInteger idx = 0; idx < self.channelStates.count; idx++) {
        if ([self.channelStates[idx] isEqualToString:stateString]) {
            _state = idx;
            break;
        }
    }
    return _state;
}

+ (NSString *_Nonnull)stateStringForChannelState:(CCNChannelState)state {
    if (state < 0 || state >= (CCNChannelState)self.channelStates.count) {
        return kCCNUndefinedString;
    }
    return self.channelStates[state];
}

+ (NSString *_Nonnull)humanReadableStateStringForChannelState:(CCNChannelState)state {
    let stateString = [self stateStringForChannelState:state];
    let firstCharacterUpperCase = [[stateString substringToIndex:1] uppercaseString];
    let result = [NSString stringWithFormat:@"%@%@", firstCharacterUpperCase, [stateString substringFromIndex:1]];

    return result;
}

// As with channelStates above, the position is the raw value of CCNStreamingBackend.
+ (NSArray *)streamingBackends {
    static NSArray *_streamingBackends = nil;
    if (!_streamingBackends) {
        _streamingBackends = @[ @"studiolink" ];
    }
    return _streamingBackends;
}

+ (CCNStreamingBackend)streamingBackendForBackendString:(NSString *_Nonnull)backendString {
    var _backend = CCNStreamingBackendUndefined;
    for (NSInteger idx = 0; idx < self.streamingBackends.count; idx++) {
        if ([self.streamingBackends[idx] isEqualToString:backendString]) {
            _backend = idx;
            break;
        }
    }
    return _backend;
}

@end
