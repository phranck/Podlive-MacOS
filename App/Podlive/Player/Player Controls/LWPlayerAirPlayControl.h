//
//  Created by Frank Gregor on 21.09.26.
//  Copyright © 2026 cocoa:naut. All rights reserved.
//

#import "LWBaseButton.h"

@class LWAirPlayReceiver;

NS_ASSUME_NONNULL_BEGIN

/**
 Where the audio plays, as the player row offers it.

 A button like the ones beside it, carrying the AirPlay mark. Clicking it opens a popover above with
 every speaker on the network in it, and choosing one sends Podlive there. The Mac itself is the
 first entry, and the one that is in force whilst nothing else is chosen.

 The button holds the choice rather than the popover, because the popover is built when it is first
 needed and exists only whilst it is open.
 */
@interface LWPlayerAirPlayControl : LWBaseButton

/// The speaker Podlive is playing to, or nil for the Mac itself.
@property (nonatomic, strong, nullable) LWAirPlayReceiver *chosenReceiver;

/**
 Called when somebody picks a different destination, with nil for the Mac itself.

 It is called when the choice is made rather than when the speaker has accepted, so whoever answers
 is the one that reports a speaker refusing.
 */
@property (nonatomic, copy, nullable) void (^receiverChangeHandler)(LWAirPlayReceiver *_Nullable receiver);

@end

NS_ASSUME_NONNULL_END
