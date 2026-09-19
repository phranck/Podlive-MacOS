//
//  Created by Frank Gregor on 19.09.26.
//  Copyright © 2026 cocoa:naut. All rights reserved.
//

#import "LWChannel.h"

NS_ASSUME_NONNULL_BEGIN

/**
 A mark on the corner of a podcast's cover.

 The ring around whatever it holds is the window's own backdrop rather than a colour, so the cover is
 genuinely cut away beneath it instead of being painted over with something that nearly matches. That
 is what makes the mark read as sitting in a hole in the artwork.

 It holds either a symbol, which makes it round, or a word, which makes it a capsule. Both are drawn
 the same way otherwise, and both appear by growing out of their own middle.

 It is a mark rather than a control, so a click on it reaches the item underneath and selects the
 podcast like a click anywhere else on the cover.
 */
@interface LWGridItemBadgeView : NSVisualEffectView

/**
 A round badge holding a symbol, such as the mark a followed podcast carries.

 @param symbol Already coloured, because a symbol of several colours cannot be tinted afterwards.
 */
- (instancetype)initWithSymbol:(NSImage *)symbol;

/**
 Draws the symbol again, for a badge holding one.

 A symbol is drawn into an image once, so its rim cannot follow the appearance the way a layer's
 border does. Give the badge the block that made it and it asks again whenever the appearance changes.
 The size must not change between answers, since the badge is built around the first one.
 */
@property (nonatomic, copy, nullable) NSImage *(^symbolProvider)(void);

/**
 A capsule holding a word, such as the state a podcast is in.

 @param text  What the badge says. Its width follows from it.
 @param color What the capsule is filled with. The word itself is always white, so this has to be dark
              enough to carry it.
 */
- (instancetype)initWithText:(NSString *)text color:(NSColor *)color;

- (instancetype)initWithFrame:(NSRect)frameRect NS_UNAVAILABLE;
- (instancetype)init NS_UNAVAILABLE;

/// Whether the badge is meant to be on screen, which a running animation may not have reached yet.
@property (nonatomic, readonly) BOOL wantsToBeVisible;

/**
 Shows or hides the badge by growing it out of its own middle and letting it settle.

 @param visible  Whether the badge belongs on this cover at all.
 @param animated Whether to travel there. A recycled item takes its badge without one, or the grid
                 would pop marks at every row that scrolls past.
 */
- (void)setVisible:(BOOL)visible animated:(BOOL)animated;

/**
 Changes what a capsule says and what colour it is, and its width with them.

 Does nothing to a badge built with a symbol, which has no word to change.

 @param crossover Whether the old word and colour fade into the new ones. A badge that is arriving or
                  leaving is better left to `-setVisible:animated:`, which grows it out of its own
                  middle, since the two animations would otherwise fight.
 */
- (void)setText:(NSString *)text color:(NSColor *)color crossover:(BOOL)crossover;

@end


/**
 What a channel state looks like on a cover.

 Kept beside the badge rather than with the model, because a colour and a word chosen to be read
 together are one decision and belong in one place.
 */
@interface LWGridItemBadgeView (ChannelState)

/// A capsule, hidden until it is given a state. It is as wide as whatever word it is then told.
+ (instancetype)stateBadge;

/// A capsule for any state that is worth saying, showing nothing for `offline` and `undefined`.
- (void)showChannelState:(LWChannelState)state animated:(BOOL)animated;

/// The colour a state is drawn in, or nil where the state is not drawn at all.
+ (nullable NSColor *)colorForChannelState:(LWChannelState)state;

/// What a state is called on screen, or nil where the state is not drawn at all.
+ (nullable NSString *)nameForChannelState:(LWChannelState)state;

@end

NS_ASSUME_NONNULL_END
