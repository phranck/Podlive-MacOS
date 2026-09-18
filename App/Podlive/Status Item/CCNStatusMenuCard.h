//
//  Created by Frank Gregor on 18/09/2026.
//  Copyright © 2026 cocoa:naut. All rights reserved.
//

/**
 The measurements the menu bar panel is built to.

 Taken from beam, which took them from musiccloud, so that the menu bar panels of applications by the
 same hand feel like applications by the same hand. Gathered here because a single value out of step is
 only visible with two panels open at once.
 */

/// The gap between two cards, and what the panel keeps to its own edge.
FOUNDATION_EXPORT const CGFloat kCCNStatusMenuSpacing;

/// How wide the panel stands.
FOUNDATION_EXPORT const CGFloat kCCNStatusMenuWidth;

/// The rounding of a card.
FOUNDATION_EXPORT const CGFloat kCCNStatusMenuCardCornerRadius;

/// What a card keeps between its edge and what it holds.
FOUNDATION_EXPORT const CGFloat kCCNStatusMenuCardPadding;

/// What the card holding the podcasts keeps instead, which is less: its rows carry room of their own.
FOUNDATION_EXPORT const CGFloat kCCNStatusMenuListCardPadding;

/// The rounding a row standing against that card's inner edge takes, which is the card's own less the
/// distance to it. That is what holds the gap between the two curves the same the whole way round.
FOUNDATION_EXPORT const CGFloat kCCNStatusMenuInnerCornerRadius;

/**
 The size macOS sets a menu in, which is the size the panel reads at.

 Asked of NSFont rather than written down, so it follows the system if the menu font ever changes. The
 typeface stays Podlive's own, because the panel is Podlive's; only the size comes from the menu.
 */
FOUNDATION_EXPORT CGFloat CCNStatusMenuFontSize(void);

/// The size of a line that qualifies the one above it.
FOUNDATION_EXPORT CGFloat CCNStatusMenuSecondaryFontSize(void);


/**
 A label that draws in the colour it is given, whatever it stands on.

 AppKit draws a text field inside a visual effect view vibrantly, which blends it into what is behind
 rather than putting it on top. Over a dark desktop that reads as intended; over a white window it
 leaves a pale name on a pale card, whilst the symbol beside it, which is an image view and gets no such
 treatment, stays perfectly readable. Turning the blending off is what makes the two agree.

 Built with +podliveLabel, like every other label in the app.
 */
@interface CCNStatusMenuLabel : NSTextField
@end


/**
 A floating card holding one group of things.

 The panel itself is transparent and only the cards carry material, which is what gives them the look
 of floating above whatever is behind the panel rather than sitting inside a window.
 */
@interface CCNStatusMenuCard : NSVisualEffectView

+ (nonnull instancetype)card;

/**
 What the card holds, laid out one under the other inside the padding.

 Anything added here spans the card, so a row does not have to be told how wide it is.
 */
@property (nonnull, nonatomic, readonly) NSStackView *contentStack;

/**
 A colour washed over the card's material, or nil for the material alone.

 What the mini player uses to take the colour of whatever is playing, the way the player bar in the
 window does.
 */
@property (nullable, nonatomic, strong) NSColor *washColor;

/**
 What the card keeps between its edge and what it holds.

 kCCNStatusMenuCardPadding on every side unless it is set, which the cards along the foot do because
 three of them share the width of the panel.
 */
@property (nonatomic, assign) NSEdgeInsets contentInsets;

/**
 Puts a view in the card.

 @param view   What to show.
 @param height How tall it stands. Pass 0 to leave it to the view itself, which is what a label that
               may wrap needs.
 */
- (void)addContentView:(nonnull NSView *)view height:(CGFloat)height;

@end


/**
 Something the panel can do, drawn as a symbol above its name.

 Stacked rather than side by side, because these sit along the foot of the panel next to one another,
 and a row of stacked pairs stays readable where a row of symbols with labels beside them does not.
 */
@interface CCNStatusMenuActionCard : CCNStatusMenuCard

/**
 A card offering one action.

 @param symbolName The SF Symbol shown above the name.
 @param title      What it does, in a word, already localized.
 @return The card, ready to go along the foot of the panel.
 */
+ (nonnull instancetype)cardWithSymbolNamed:(nonnull NSString *)symbolName title:(nonnull NSString *)title;

/** Run when the card is clicked. */
@property (nullable, nonatomic, copy) void (^actionHandler)(void);

@end
