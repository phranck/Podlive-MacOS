//
//  Created by Frank Gregor on 27/06/2017.
//  Copyright © 2017 cocoa:naut. All rights reserved.
//

@class CCNChannelGridItemControlView;
@class CCNChannel;

@interface CCNChannelGridItemView : NSView

@property (nonatomic, readonly) NSView *imageContainer;
@property (nonatomic, readonly) NSImageView *imageView;

/** The mark on the cover's top right corner that says the podcast is subscribed. Hidden until it is. */
@property (nonatomic, readonly) NSView *subscriptionBadge;

/**
 Shows or hides that mark.

 @param visible  Whether the podcast is subscribed.
 @param animated Whether the badge grows out of its own middle on the way in and back into it on the
                 way out. A recycled item takes its badge without that.
 */
- (void)setSubscriptionBadgeVisible:(BOOL)visible animated:(BOOL)animated;
@property (nonatomic, readonly) NSTextField *textField;
@property (nonatomic, readonly) NSTextField *channelStatusLabel;
@property (nonatomic, strong) CCNChannelGridItemControlView *controlView;
@property (nonatomic, assign) BOOL trackingAreaEnabled;

@end
