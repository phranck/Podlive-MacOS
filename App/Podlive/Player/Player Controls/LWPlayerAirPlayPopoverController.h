//
//  Created by Frank Gregor on 21.09.26.
//  Copyright © 2026 cocoa:naut. All rights reserved.
//

@class LWAirPlayReceiver;

NS_ASSUME_NONNULL_BEGIN

/**
 The list of speakers behind the AirPlay button.

 The Mac itself stands first and is always there. Under it come the speakers on the network, as they
 are found, sorted by name. The one in force carries a tick.

 Browsing runs for as long as the popover is open and stops when it closes, because a browse that
 nobody is looking at costs a socket and a thread for nothing.
 */
@interface LWPlayerAirPlayPopoverController : NSViewController

/// The speaker that is playing, or nil for the Mac itself.
@property (nonatomic, strong, nullable) LWAirPlayReceiver *chosenReceiver;

/// Called when somebody picks a row, with nil for the Mac itself.
@property (nonatomic, copy, nullable) void (^receiverChangeHandler)(LWAirPlayReceiver *_Nullable receiver);

@end

NS_ASSUME_NONNULL_END
