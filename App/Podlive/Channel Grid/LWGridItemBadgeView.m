//
//  Created by Frank Gregor on 19.09.26.
//  Copyright © 2026 cocoa:naut. All rights reserved.
//

#import "LWGridItemBadgeView.h"
#import "NSColor+Podlive.h"
#import "NSFont+Podlive.h"

static NSString *const kBadgeScaleAnimationKey = @"LWGridItemBadgeScale";
static NSString *const kBadgeCrossoverAnimationKey = @"LWGridItemBadgeCrossover";

// Long enough to be seen as one word becoming another, short enough that a podcast changing state does
// not hold the eye whilst the rest of the grid carries on.
static const NSTimeInterval kCrossoverDuration = 0.25;

@interface LWGridItemBadgeView ()
@property (nonatomic, assign) BOOL wantsToBeVisible;

/// The filled capsule inside the ring, and the word on it. Both nil on a badge holding a symbol.
@property (nonatomic, strong, nullable) NSView *capsule;
@property (nonatomic, strong, nullable) NSTextField *label;

/// Kept as a colour rather than only as the layer's, which holds a CGColor and cannot follow an
/// appearance change on its own.
@property (nonatomic, strong, nullable) NSColor *color;

/// The one measurement that moves whilst the badge lives, since a capsule is as wide as its word.
@property (nonatomic, strong) NSLayoutConstraint *widthConstraint;

/// Where a drawn symbol lives, so it can be drawn again when the appearance changes.
@property (nonatomic, strong, nullable) NSImageView *symbolView;
@end

@implementation LWGridItemBadgeView

// MARK: - The two shapes

- (instancetype)initWithSymbol:(NSImage *)symbol {
    self = [self initWithRingAroundSize:symbol.size rounding:symbol.size.width / 2];
    if (!self) return nil;

    let symbolView = NSImageView.new;
    symbolView.translatesAutoresizingMaskIntoConstraints = NO;
    symbolView.image = symbol;
    self.symbolView = symbolView;
    [self addSubview:symbolView];

    [NSLayoutConstraint activateConstraints:@[
        [symbolView.centerXAnchor constraintEqualToAnchor:self.centerXAnchor],
        [symbolView.centerYAnchor constraintEqualToAnchor:self.centerYAnchor],
        [symbolView.widthAnchor constraintEqualToConstant:symbol.size.width],
        [symbolView.heightAnchor constraintEqualToConstant:symbol.size.height]
    ]];

    return self;
}

// Both shapes stand this tall, so the ends of a capsule are the circle of the mark beside it rather
// than something slightly rounder. It is the followed mark's own content: its symbol with the rim drawn
// around it, which is what `+outlinedSymbolNamed:` hands back.
+ (CGFloat)contentHeight {
    return kLWSubscribeBadgePointSize + (2 * kLWGridItemBadgeOutlineWidth);
}

// What the badge measures for a word. The white rim is added rather than taken out, because a layer
// draws its border inside its own bounds and would otherwise eat into the space either side.
+ (CGFloat)capsuleWidthForText:(NSString *)text {
    let label = [self labelWithText:text];

    return (ceil(label.intrinsicContentSize.width)
            + (2 * kLWStateBadgePaddingHorizontal)
            + (2 * kLWGridItemBadgeOutlineWidth));
}

- (instancetype)initWithText:(NSString *)text color:(NSColor *)color {
    let label = [self.class labelWithText:text];

    // The width is the word's. The height is not: it is whatever the mark beside it stands, so the ends
    // of the capsule are that mark's circle.
    let capsuleSize = NSMakeSize([self.class capsuleWidthForText:text], self.class.contentHeight);

    self = [self initWithRingAroundSize:capsuleSize rounding:capsuleSize.height / 2];
    if (!self) return nil;

    // A layer of its own rather than a background on the effect view, because the effect view is the
    // backdrop ring: colouring it would fill the hole that ring cuts instead of sitting inside it.
    //
    // The rim around it is what the followed mark carries too, where it is the symbol drawn eight times
    // in white behind the filled one because a glyph has no shape to stroke. A capsule does, so a
    // border of the same width is the same thing said shorter. It is what keeps either of them legible
    // on cover art of any colour.
    let capsule = NSView.new;
    capsule.translatesAutoresizingMaskIntoConstraints = NO;
    capsule.wantsLayer = YES;
    capsule.layer.cornerRadius = capsuleSize.height / 2;
    capsule.layer.borderWidth = kLWGridItemBadgeOutlineWidth;
    capsule.layer.borderColor = NSColor.badgeOutlineColor.CGColor;
    [self addSubview:capsule];

    self.color = color;
    capsule.layer.backgroundColor = color.CGColor;

    [capsule addSubview:label];
    self.capsule = capsule;
    self.label = label;

    // The capsule follows the badge's own width, which is the one thing that moves when the word
    // changes. Pinning it to the edges rather than giving it a width of its own means one constraint to
    // adjust instead of two that could disagree.
    [NSLayoutConstraint activateConstraints:@[
        [capsule.leftAnchor constraintEqualToAnchor:self.leftAnchor constant:kLWGridItemBadgeRingWidth],
        [capsule.rightAnchor constraintEqualToAnchor:self.rightAnchor constant:-kLWGridItemBadgeRingWidth],
        [capsule.topAnchor constraintEqualToAnchor:self.topAnchor constant:kLWGridItemBadgeRingWidth],
        [capsule.bottomAnchor constraintEqualToAnchor:self.bottomAnchor constant:-kLWGridItemBadgeRingWidth],

        [label.centerXAnchor constraintEqualToAnchor:capsule.centerXAnchor],
        [label.centerYAnchor constraintEqualToAnchor:capsule.centerYAnchor]
    ]];

    return self;
}

// What both shapes share: a backdrop that cuts the cover away, one ring wide, around whatever the
// badge holds. The size and the rounding asked for are the content's, not this view's.
- (instancetype)initWithRingAroundSize:(NSSize)contentSize rounding:(CGFloat)rounding {
    self = [super initWithFrame:NSZeroRect];
    if (!self) return nil;

    self.translatesAutoresizingMaskIntoConstraints = NO;
    self.blendingMode = NSVisualEffectBlendingModeBehindWindow;

    // Held back with the window rather than always at full strength. The surface the covers lie on does
    // the same, and measured against the gap between two covers this ring is (74,74,74) beside (74,74,74)
    // whilst the window is in front and (44,44,44) beside (44,44,44) once it is not. Forced active it
    // stayed at 74 whilst everything around it went to 44, and the ring stood out on its own.
    self.state = NSVisualEffectStateFollowsWindowActiveState;

    let size = NSMakeSize(contentSize.width + (2 * kLWGridItemBadgeRingWidth),
                          contentSize.height + (2 * kLWGridItemBadgeRingWidth));
    self.maskImage = [self maskOfSize:size rounding:rounding + kLWGridItemBadgeRingWidth];

    // Held, because a capsule is as wide as the word on it and the word changes.
    self.widthConstraint = [self.widthAnchor constraintEqualToConstant:size.width];
    self.widthConstraint.active = YES;
    [self.heightAnchor constraintEqualToConstant:size.height].active = YES;

    return self;
}

// A visual effect view takes its shape from a mask image, and the image is stretched from its middle,
// so the caps have to name everything the rounding touches or a resize would smear the corners flat.
// Naming exactly the rounding and no more is what lets one mask serve a capsule at any width, which a
// capsule needs because its word changes. On a circle the rounding is half of either side anyway, so
// nothing is left to stretch and the shape cannot move.
- (NSImage *)maskOfSize:(NSSize)size rounding:(CGFloat)rounding {
    let mask = [NSImage imageWithSize:size flipped:NO drawingHandler:^BOOL(NSRect rect) {
        [NSColor.blackColor setFill];
        [[NSBezierPath bezierPathWithRoundedRect:rect xRadius:rounding yRadius:rounding] fill];

        return YES;
    }];

    mask.capInsets = NSEdgeInsetsMake(rounding, rounding, rounding, rounding);
    mask.resizingMode = NSImageResizingModeStretch;

    return mask;
}

+ (NSFont *)badgeFont {
    return [NSFont fontWithName:NSFont.podliveBoldFontName size:kLWStateBadgeFontSize];
}

+ (NSTextField *)labelWithText:(NSString *)text {
    let label = [NSTextField labelWithString:text];
    label.translatesAutoresizingMaskIntoConstraints = NO;
    label.font = self.badgeFont;
    label.textColor = NSColor.whiteColor;
    label.alignment = NSTextAlignmentCenter;

    return label;
}

// MARK: - Changing what it says

- (void)setText:(NSString *)text color:(NSColor *)color crossover:(BOOL)crossover {
    if (!self.label || ([self.label.stringValue isEqualToString:text] && [self.color isEqual:color])) {
        return;
    }

    // The word and the colour fade into the new ones rather than being swapped in a single frame, which
    // on a grid of covers reads as a flicker. Both layers carry the transition: the capsule for the
    // colour, the label for the word.
    if (crossover) {
        let fade = CATransition.animation;
        fade.type = kCATransitionFade;
        fade.duration = kCrossoverDuration;

        [self.capsule.layer addAnimation:fade forKey:kBadgeCrossoverAnimationKey];
        [self.label.layer addAnimation:fade forKey:kBadgeCrossoverAnimationKey];
    }

    self.label.stringValue = text;
    self.color = color;
    self.capsule.layer.backgroundColor = color.CGColor;

    // The capsule is as wide as its word, so a longer one widens it. It travels with the fade rather
    // than jumping ahead of it.
    let width = [self.class capsuleWidthForText:text] + (2 * kLWGridItemBadgeRingWidth);
    if (width == self.widthConstraint.constant) {
        return;
    }

    if (!crossover) {
        self.widthConstraint.constant = width;
        return;
    }

    [NSAnimationContext runAnimationGroup:^(NSAnimationContext *context) {
        context.duration = kCrossoverDuration;
        context.allowsImplicitAnimation = YES;
        self.widthConstraint.animator.constant = width;
        [self.superview layoutSubtreeIfNeeded];
    }];
}

// A dynamic colour handed to a layer is resolved there and then, and a symbol drawn into an image is
// resolved the moment it is drawn. Both go on showing whichever appearance was current when they were
// asked, so both are asked again.
- (void)viewDidChangeEffectiveAppearance {
    [super viewDidChangeEffectiveAppearance];

    [self.effectiveAppearance performAsCurrentDrawingAppearance:^{
        if (self.capsule) {
            self.capsule.layer.backgroundColor = self.color.CGColor;
            self.capsule.layer.borderColor = NSColor.badgeOutlineColor.CGColor;
        }

        if (self.symbolView && self.symbolProvider) {
            self.symbolView.image = self.symbolProvider();
        }
    }];
}

// MARK: - Coming and going

- (void)setVisible:(BOOL)visible animated:(BOOL)animated {
    // Every item hears that something changed, and for all but one of them nothing has. Without this
    // they would all plop at once.
    let alreadyThere = (visible == self.wantsToBeVisible
                        && visible == !self.isHidden
                        && [self.layer animationForKey:kBadgeScaleAnimationKey] == nil);

    self.wantsToBeVisible = visible;

    if (alreadyThere) {
        return;
    }

    [self.layer removeAnimationForKey:kBadgeScaleAnimationKey];

    if (!animated) {
        self.layer.transform = CATransform3DIdentity;
        self.hidden = !visible;

        return;
    }

    self.hidden = NO;

    let travel = LWPopAnimation(self.bounds.size, visible);

    @weakify(self);
    [CATransaction begin];
    [CATransaction setCompletionBlock:^{
        @strongify(self);

        // What it was asked for last is what it ends up as. An animation interrupted half way by a row
        // being recycled would otherwise leave a mark on the wrong podcast.
        [self.layer removeAnimationForKey:kBadgeScaleAnimationKey];
        self.layer.transform = CATransform3DIdentity;
        self.hidden = !self.wantsToBeVisible;
    }];
    [self.layer addAnimation:travel forKey:kBadgeScaleAnimationKey];
    [CATransaction commit];
}

- (NSView *)hitTest:(NSPoint)point {
    return nil;
}

@end


@implementation LWGridItemBadgeView (ChannelState)

+ (instancetype)stateBadge {
    // Built with a word so the capsule has a shape from the start. Which word does not matter: the
    // badge is hidden until it is given a state, and it takes its width from whatever it is then told.
    let badge = [[self alloc] initWithText:[self nameForChannelState:LWChannelStateLive]
                                     color:[self colorForChannelState:LWChannelStateLive]];
    badge.hidden = YES;

    return badge;
}

- (void)showChannelState:(LWChannelState)state animated:(BOOL)animated {
    let color = [LWGridItemBadgeView colorForChannelState:state];
    let name = [LWGridItemBadgeView nameForChannelState:state];

    if (!color || !name) {
        [self setVisible:NO animated:animated];
        return;
    }

    // A badge already on screen fades from one word to the next. One that is arriving grows out of its
    // own middle with the new word already on it, and doing both at once would fight.
    let crossover = (animated && self.wantsToBeVisible && !self.isHidden);

    [self setText:name color:color crossover:crossover];
    [self setVisible:YES animated:animated];
}

// The colours a control room signals with, as far as a cover has room for them. Neither switch below
// carries a default, so a state added to the enum stops the build here rather than turning up on
// screen unnamed and uncoloured.
//
// Blue is deliberately absent: NSColor.subscriptionColor is Podlive's own blue and already means
// "followed" on the mark standing beside these.
+ (NSColor *)colorForChannelState:(LWChannelState)state {
    let signal = [self signalColorForChannelState:state];

    // Every one of them is taken down until the word on it can be read. At full strength not one is
    // dark enough: the system yellow carries a contrast ratio of 1.51 against white, where 4.5 is what
    // normal text wants.
    return signal.readableUnderWhiteText;
}

+ (NSColor *)signalColorForChannelState:(LWChannelState)state {
    switch (state) {
        // The standby lamp: the microphone is about to open.
        case LWChannelStatePreshow:  return NSColor.systemYellowColor;

        // The ON AIR lamp, which is red wherever there is one.
        case LWChannelStateLive:     return NSColor.systemRedColor;

        // On air and paused, which sits between standby and on air.
        case LWChannelStateBreak:    return NSColor.systemOrangeColor;

        // The show has ended whilst the stream is still up. Cool rather than hot, so it is plainly not
        // one of the two states around a live show.
        case LWChannelStatePostShow: return NSColor.systemTealColor;

        // Reachable, nothing being broadcast. The studio-free lamp.
        case LWChannelStateOnline:   return NSColor.systemGreenColor;

        // A test transmission, and plainly not a programme. The colour bars of a test card, and the one
        // colour a broadcast never wears by accident.
        case LWChannelStateTest:     return NSColor.systemPurpleColor;

        // The absence of a state rather than one of them.
        case LWChannelStateOffline:
        case LWChannelStateUndefined: return nil;
    }
}

// The words keep their English spelling in German too. Preshow, Postshow and Live are what the
// Ultraschall and StudioLink community say in German sentences, and translating two of the six whilst
// leaving four would read worse than translating none. They go through the catalogues all the same, so
// giving them German words later moves no code.
+ (NSString *)nameForChannelState:(LWChannelState)state {
    switch (state) {
        case LWChannelStatePreshow:  return NSLocalizedString(@"Preshow", @"Grid item state badge");
        // The one that shouts, as the lamp it stands for does.
        case LWChannelStateLive:     return NSLocalizedString(@"Live", @"Grid item state badge").localizedUppercaseString;
        case LWChannelStateBreak:    return NSLocalizedString(@"Break", @"Grid item state badge");
        case LWChannelStatePostShow: return NSLocalizedString(@"Postshow", @"Grid item state badge");
        case LWChannelStateOnline:   return NSLocalizedString(@"Online", @"Grid item state badge");
        case LWChannelStateTest:     return NSLocalizedString(@"Test", @"Grid item state badge");

        case LWChannelStateOffline:
        case LWChannelStateUndefined: return nil;
    }
}

@end
