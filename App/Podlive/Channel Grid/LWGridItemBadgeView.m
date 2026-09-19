//
//  Created by Frank Gregor on 19.09.26.
//  Copyright © 2026 cocoa:naut. All rights reserved.
//

#import "LWGridItemBadgeView.h"
#import "NSColor+Podlive.h"
#import "NSFont+Podlive.h"

static NSString *const kBadgeScaleAnimationKey     = @"LWGridItemBadgeScale";
static NSString *const kBadgeCrossoverAnimationKey = @"LWGridItemBadgeCrossover";

// Long enough to be seen as one word becoming another, short enough that a podcast changing state does
// not hold the eye whilst the rest of the grid carries on.
static const NSTimeInterval kCrossoverDuration = 0.25;

@interface LWGridItemBadgeView ()
@property (nonatomic, assign) BOOL wantsToBeVisible;

/// The coloured area inside the ring, carrying the rim. Every badge has exactly one.
@property (nonatomic, strong) NSView *shape;

/// What it is filled with, kept as a colour because a layer holds a CGColor and cannot follow an
/// appearance change on its own.
@property (nonatomic, strong) NSColor *color;

/// The badge's own width, which is the one measurement that moves: a capsule is as wide as its word.
@property (nonatomic, strong) NSLayoutConstraint *widthConstraint;

// What the badge holds. Exactly one of these is ever set.
@property (nonatomic, strong, nullable) NSImage *symbol;
@property (nonatomic, copy, nullable) NSString *text;

// The view that draws it, made by -render the first time it is needed.
@property (nonatomic, strong, nullable) NSImageView *symbolView;
@property (nonatomic, strong, nullable) NSTextField *label;
@end

@implementation LWGridItemBadgeView

// MARK: - What every badge is

/**
 The badge itself: a ring in the colour of the surface behind the covers, and a coloured shape in it.

 The only place any of it is made. Nothing here knows whether the badge will hold a symbol or a word;
 a circle and a capsule differ by the width they are given and by nothing else.
 */
- (instancetype)initWithShapeOfSize:(NSSize)shapeSize color:(NSColor *)color {
    self = [super initWithFrame:NSZeroRect];
    if (!self) return nil;

    self.translatesAutoresizingMaskIntoConstraints = NO;
    self.wantsLayer = YES;

    let size = NSMakeSize(shapeSize.width + (2 * kLWGridItemBadgeRingWidth),
                          shapeSize.height + (2 * kLWGridItemBadgeRingWidth));

    // The colour of the surface the covers lie on, so the ring reads as the cover being cut away and
    // the background showing through rather than as something laid on top of the artwork.
    //
    // A colour and not a material. The scroll view and the collection view are both clear, so what
    // stands beside a cover is the window's own background colour; a visual effect view would blur the
    // desktop behind the window instead, which is a different thing and looks like a frosted blob on
    // the artwork.
    self.layer.backgroundColor = NSColor.windowBackgroundColor.CGColor;
    self.layer.cornerRadius = size.height / 2;

    self.widthConstraint = [self.widthAnchor constraintEqualToConstant:size.width];
    self.widthConstraint.active = YES;
    [self.heightAnchor constraintEqualToConstant:size.height].active = YES;

    // A view of its own rather than a background on the effect view, because the effect view is the
    // backdrop ring: colouring it would fill the hole that ring cuts instead of sitting inside it.
    //
    // No rim of its own. The ring around it is the surface the covers lie on, which already separates
    // the badge from the artwork, and a second line inside it is the same job done twice: in the dark
    // appearance the two read as a deliberate double edge, and in the light one they merge into a pale
    // band with a line floating in it. The follow button in the overlay does carry a rim, because it
    // has no ring and nothing else to separate it.
    let shape = NSView.new;
    shape.translatesAutoresizingMaskIntoConstraints = NO;
    shape.wantsLayer = YES;
    shape.layer.cornerRadius = shapeSize.height / 2;
    shape.layer.backgroundColor = color.CGColor;
    [self addSubview:shape];

    self.shape = shape;
    self.color = color;

    // Pinned to the badge's edges rather than given a size of its own, so the one constraint that moves
    // when a word changes is the badge's width and the shape follows it.
    [NSLayoutConstraint activateConstraints:@[
        [shape.leftAnchor constraintEqualToAnchor:self.leftAnchor constant:kLWGridItemBadgeRingWidth],
        [shape.rightAnchor constraintEqualToAnchor:self.rightAnchor constant:-kLWGridItemBadgeRingWidth],
        [shape.topAnchor constraintEqualToAnchor:self.topAnchor constant:kLWGridItemBadgeRingWidth],
        [shape.bottomAnchor constraintEqualToAnchor:self.bottomAnchor constant:-kLWGridItemBadgeRingWidth]
    ]];

    return self;
}

// MARK: - The two of them

/// Every badge stands this tall, so the ends of a capsule are the circle of a symbol badge exactly.
+ (CGFloat)shapeHeight {
    return kLWBadgeShapeHeight;
}

/// How wide the shape has to be for a word, which is the word plus what stands either side of it.
+ (CGFloat)shapeWidthForText:(NSString *)text {
    let label = [self labelWithText:text];

    return ceil(label.intrinsicContentSize.width) + (2 * kLWStateBadgePaddingHorizontal);
}

- (instancetype)initWithSymbol:(NSImage *)symbol color:(NSColor *)color {
    self = [self initWithShapeOfSize:NSMakeSize(self.class.shapeHeight, self.class.shapeHeight) color:color];
    if (!self) return nil;

    self.symbol = symbol;
    [self render];

    return self;
}

- (instancetype)initWithText:(NSString *)text color:(NSColor *)color {
    self = [self initWithShapeOfSize:NSMakeSize([self.class shapeWidthForText:text], self.class.shapeHeight)
                               color:color];
    if (!self) return nil;

    self.text = text;
    [self render];

    return self;
}

/**
 Draws what the badge holds onto the shape: a symbol, or a word, and never both.

 The one place in the class that asks which it is. Everything around it was built without knowing.
 */
- (void)render {
    if (self.symbol) {
        if (!self.symbolView) {
            let symbolView = NSImageView.new;
            symbolView.translatesAutoresizingMaskIntoConstraints = NO;

            // White on the colour, as a word is, so the symbol handed in needs no colours of its own
            // and no rim around it: the badge carries both.
            symbolView.contentTintColor = NSColor.whiteColor;
            self.symbolView = symbolView;

            [self.shape addSubview:symbolView];
            [self centreOnShape:symbolView raisedBy:0.0];
        }

        self.symbolView.image = self.symbol;

        return;
    }

    if (!self.label) {
        self.label = [self.class labelWithText:(self.text ?: @"")];

        [self.shape addSubview:self.label];
        [self centreOnShape:self.label raisedBy:-[self.class capitalsCentringOffset]];
    }

    self.label.stringValue = (self.text ?: @"");
}

- (void)centreOnShape:(NSView *)view raisedBy:(CGFloat)offset {
    [NSLayoutConstraint activateConstraints:@[
        [view.centerXAnchor constraintEqualToAnchor:self.shape.centerXAnchor],
        [view.centerYAnchor constraintEqualToAnchor:self.shape.centerYAnchor constant:offset]
    ]];
}

/**
 How far the word has to come down for the middle of its capitals to sit on the middle of the shape.

 A text field's frame reserves room under the baseline for a descender, and capitals have none, so
 centring the frame leaves the word sitting high. Measured with the project's own bold at 13 points
 that is half a point, which is plainly visible on a shape this size.

 On the capitals rather than on the ink, because the ink is not the same twice: a round letter
 overshoots the cap height and a straight one does not, so POSTSHOW and LIVE would sit at different
 heights and the badge would shift as the state changed.
 */
+ (CGFloat)capitalsCentringOffset {
    let label = [self labelWithText:@"X"];
    let font = label.font;
    let capitalsCentreFromTop = font.ascender - (font.capHeight / 2.0);

    return (label.intrinsicContentSize.height / 2.0) - capitalsCentreFromTop;
}

+ (NSTextField *)labelWithText:(NSString *)text {
    let label = [NSTextField labelWithString:text];
    label.translatesAutoresizingMaskIntoConstraints = NO;
    label.font = [NSFont fontWithName:NSFont.podliveBoldFontName size:kLWStateBadgeFontSize];
    label.textColor = NSColor.whiteColor;
    label.alignment = NSTextAlignmentCenter;

    return label;
}

// MARK: - Changing what it says

- (void)setText:(NSString *)text color:(NSColor *)color crossover:(BOOL)crossover {
    if (self.symbol || ([self.text isEqualToString:text] && [self.color isEqual:color])) {
        return;
    }

    // The word and the colour fade into the new ones rather than being swapped in a single frame, which
    // on a grid of covers reads as a flicker. Both layers carry the transition: the shape for the
    // colour, the label for the word.
    if (crossover) {
        let fade = CATransition.animation;
        fade.type = kCATransitionFade;
        fade.duration = kCrossoverDuration;

        [self.shape.layer addAnimation:fade forKey:kBadgeCrossoverAnimationKey];
        [self.label.layer addAnimation:fade forKey:kBadgeCrossoverAnimationKey];
    }

    self.text = text;
    self.color = color;
    self.shape.layer.backgroundColor = color.CGColor;
    [self render];

    // The capsule is as wide as its word, so a longer one widens it. It travels with the fade rather
    // than jumping ahead of it.
    let width = [self.class shapeWidthForText:text] + (2 * kLWGridItemBadgeRingWidth);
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

// A dynamic colour handed to a layer is resolved there and then, so the layer goes on showing whichever
// appearance was current when it was asked. Asking again is what keeps the shape in step. Nothing else
// needs it: a symbol is tinted by the view that draws it, and a word is white in both appearances.
- (void)viewDidChangeEffectiveAppearance {
    [super viewDidChangeEffectiveAppearance];

    [self.effectiveAppearance performAsCurrentDrawingAppearance:^{
        self.layer.backgroundColor = NSColor.windowBackgroundColor.CGColor;
        self.shape.layer.backgroundColor = self.color.CGColor;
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

// Set in capitals, as a lamp in a control room is lettered. One place rather than six, so a word
// added later is set the same way without anybody remembering to do it.
//
// The words keep their English spelling in German too. Preshow, Postshow and Live are what the
// Ultraschall and StudioLink community say in German sentences, and translating two of the six whilst
// leaving four would read worse than translating none. They go through the catalogues all the same, so
// giving them German words later moves no code.
+ (NSString *)nameForChannelState:(LWChannelState)state {
    return [self plainNameForChannelState:state].localizedUppercaseString;
}

+ (NSString *)plainNameForChannelState:(LWChannelState)state {
    switch (state) {
        case LWChannelStatePreshow:  return NSLocalizedString(@"Preshow", @"Grid item state badge");
        case LWChannelStateLive:     return NSLocalizedString(@"Live", @"Grid item state badge");
        case LWChannelStateBreak:    return NSLocalizedString(@"Break", @"Grid item state badge");
        case LWChannelStatePostShow: return NSLocalizedString(@"Postshow", @"Grid item state badge");
        case LWChannelStateOnline:   return NSLocalizedString(@"Online", @"Grid item state badge");
        case LWChannelStateTest:     return NSLocalizedString(@"Test", @"Grid item state badge");

        case LWChannelStateOffline:
        case LWChannelStateUndefined: return nil;
    }
}

@end
