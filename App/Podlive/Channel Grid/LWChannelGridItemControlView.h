//
//  Created by Frank Gregor on 28/02/2017.
//  Copyright © 2017 cocoa:naut. All rights reserved.
//

@class LWChannel;
@class LWPlayerPlayPauseButton;

@interface LWChannelGridItemControlView : NSView

@property (nonatomic, weak) LWChannel *channel;
@property (nonatomic, readonly) LWPlayerPlayPauseButton *playPauseButton;
@property (nonatomic, readonly) NSButton *subscribeButton;

@end
