//
//  Created by Frank Gregor on 21/04/2017.
//  Copyright © 2017 cocoa:naut. All rights reserved.
//

#import "LWChannel.h"

@interface LWChannel (Convenience)

+ (LWChannelState)channelStateForStateString:(NSString *_Nonnull)stateString;
+ (NSString *_Nonnull)stateStringForChannelState:(LWChannelState)state;
+ (NSString *_Nonnull)humanReadableStateStringForChannelState:(LWChannelState)state;
+ (LWStreamingBackend)streamingBackendForBackendString:(NSString *_Nonnull)backendString;

@end
