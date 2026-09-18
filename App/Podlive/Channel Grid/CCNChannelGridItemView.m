//
//  Created by Frank Gregor on 27/06/2017.
//  Copyright © 2017 cocoa:naut. All rights reserved.
//

#import "CCNApplicationDelegate.h"
#import "CCNApplicationViewController.h"
#import "CCNChannelGridItemView.h"
#import "CCNChannelGridItemControlView.h"
#import "CCNChannel.h"

#import "CCNPlayer.h"
#import "CCNPlayerView.h"
#import "CCNPlayerViewController.h"
#import "CCNPlayerPlayPauseButton.h"

#import "NSFont+Podlive.h"
#import "NSImage+Podlive.h"
#import "NSImageView+Podlive.h"
#import "NSTextField+Tools.h"
#import "NSView+Podlive.h"


static const CGFloat kLabelTopConstraintConstant = 2.0;

static NSString *const kBadgeScaleAnimationKey = @"CCNSubscriptionBadgeScale";

// Not quite nothing, because a layer scaled to zero has nothing to grow out of and arrives without
// the first part of its travel.
static const CGFloat kBadgeHiddenScale = 0.01;

// The spring the badge arrives on. Lightly damped on purpose: it comes in with more speed than it
// needs, carries about a quarter past its size and drops back. Damped near critical the overshoot
// comes to a single pixel, which is a change of size rather than a bounce.
static const CGFloat kBadgeSpringMass = 1.0;
static const CGFloat kBadgeSpringStiffness = 420.0;
static const CGFloat kBadgeSpringDamping = 17.0;
static const CGFloat kBadgeSpringInitialVelocity = 6.0;

// How finely that spring is sampled when it is played backwards. Enough that the steps between the
// samples are smaller than anything the eye follows.
static const NSUInteger kBadgeSpringSampleCount = 120;

// The badge counts as arrived once it is this close to its size. Going in, that last stretch is
// invisible. Coming out it is played first, and half a second of a mark sitting perfectly still is the
// whole of what a click looks like it did.
static const CGFloat kBadgeSettledTolerance = 0.5;

// Scaling a layer-backed view about its middle is done in the transform rather than by moving the
// layer's anchor, which AppKit positions the layer by and would shift the badge by half its size.
static CATransform3D CCNScaleAboutCentre(NSSize size, CGFloat scale) {
    CATransform3D transform = CATransform3DMakeTranslation(size.width / 2, size.height / 2, 0.0);
    transform = CATransform3DScale(transform, scale, scale, 1.0);

    return CATransform3DTranslate(transform, -size.width / 2, -size.height / 2, 0.0);
}

/**
 The path the spring above travels, sampled at even intervals and cut where it has arrived.

 Core Animation solves this for itself on the way in, and offers no way to ask it what it did. Going
 out is the same journey read from the far end, so it has to be worked out here to be reversed.

 @param duration   How long the spring takes to settle.
 @param edgeLength How wide the badge is, which is what turns a difference in scale into one on screen.
 @return One scale per sample, from the starting size to the resting one. Fewer than were taken,
         because everything after the badge has visibly arrived is dropped.
 */
static NSArray<NSNumber *> *CCNBadgeSpringSamples(NSTimeInterval duration, CGFloat edgeLength) {
    let samples = [NSMutableArray arrayWithCapacity:kBadgeSpringSampleCount];

    // Integrated in far smaller steps than are sampled, because the spring is stiff and a coarse step
    // would wander off the curve it is meant to be following.
    let stepCount = kBadgeSpringSampleCount * 40;
    let step = duration / stepCount;

    CGFloat position = kBadgeHiddenScale;
    CGFloat velocity = kBadgeSpringInitialVelocity * (1.0 - kBadgeHiddenScale);
    NSUInteger lastMovingSample = 0;

    for (NSUInteger index = 0; index <= stepCount; index++) {
        if (index % 40 == 0) {
            if (fabs(position - 1.0) * edgeLength >= kBadgeSettledTolerance) {
                lastMovingSample = samples.count;
            }
            [samples addObject:@(position)];
        }

        let acceleration = ((-kBadgeSpringStiffness * (position - 1.0)) - (kBadgeSpringDamping * velocity)) / kBadgeSpringMass;
        velocity += acceleration * step;
        position += velocity * step;
    }

    // One sample past the last moving one, which is the first that counts as arrived.
    return [samples subarrayWithRange:NSMakeRange(0, MIN(lastMovingSample + 2, samples.count))];
}

/** How long those samples cover, which is less than the settling duration once the tail is cut. */
static NSTimeInterval CCNBadgeSpringDuration(NSTimeInterval settlingDuration, NSUInteger sampleCount) {
    return settlingDuration * (sampleCount - 1) / kBadgeSpringSampleCount;
}

/**
 The mark a subscribed podcast carries on the corner of its cover.

 The ring around the mark is the window's own backdrop rather than a colour, so the cover is genuinely
 cut away beneath it instead of being painted over with something that nearly matches. That is what
 makes the mark read as sitting in a hole in the artwork.

 It is a mark rather than a control, so a click on it reaches the item underneath and selects the
 podcast like a click anywhere else on the cover.
 */
@interface CCNSubscriptionBadgeView : NSVisualEffectView
@property (nonatomic, assign) BOOL wantsToBeVisible;
@end

@implementation CCNSubscriptionBadgeView

- (instancetype)initWithSymbol:(NSImage *)symbol {
    self = [super initWithFrame:NSZeroRect];
    if (!self) return nil;

    self.translatesAutoresizingMaskIntoConstraints = NO;
    self.blendingMode = NSVisualEffectBlendingModeBehindWindow;

    // Held back with the window rather than always at full strength. The surface the covers lie on does
    // the same, and measured against the gap between two covers this ring is (74,74,74) beside (74,74,74)
    // whilst the window is in front and (44,44,44) beside (44,44,44) once it is not. Forced active it
    // stayed at 74 whilst everything around it went to 44, and the ring stood out on its own.
    self.state = NSVisualEffectStateFollowsWindowActiveState;

    let edgeLength = symbol.size.width + (2 * kCCNSubscribeBadgeRingWidth);
    self.maskImage = [self circularMaskOfEdgeLength:edgeLength];

    let symbolView = NSImageView.new;
    symbolView.translatesAutoresizingMaskIntoConstraints = NO;
    symbolView.image = symbol;
    [self addSubview:symbolView];

    [NSLayoutConstraint activateConstraints:@[
        [self.widthAnchor constraintEqualToConstant:edgeLength],
        [self.heightAnchor constraintEqualToConstant:edgeLength],
        [symbolView.centerXAnchor constraintEqualToAnchor:self.centerXAnchor],
        [symbolView.centerYAnchor constraintEqualToAnchor:self.centerYAnchor],
        [symbolView.widthAnchor constraintEqualToConstant:symbol.size.width],
        [symbolView.heightAnchor constraintEqualToConstant:symbol.size.height]
    ]];

    return self;
}

// A visual effect view takes its shape from a mask image, and the image is stretched from its middle,
// so the caps have to name the whole of it or a resize would smear the circle into a capsule.
- (NSImage *)circularMaskOfEdgeLength:(CGFloat)edgeLength {
    let mask = [NSImage imageWithSize:NSMakeSize(edgeLength, edgeLength) flipped:NO drawingHandler:^BOOL(NSRect rect) {
        [NSColor.blackColor setFill];
        [[NSBezierPath bezierPathWithOvalInRect:rect] fill];

        return YES;
    }];

    mask.capInsets = NSEdgeInsetsMake(edgeLength / 2, edgeLength / 2, edgeLength / 2, edgeLength / 2);
    mask.resizingMode = NSImageResizingModeStretch;

    return mask;
}

/**
 Shows or hides the badge by growing it out of its own middle and letting it settle.

 @param visible  Whether the podcast is subscribed.
 @param animated Whether to travel there. A recycled item takes its badge without one, or the grid
                 would pop marks at every row that scrolls past.
 */
- (void)setVisible:(BOOL)visible animated:(BOOL)animated {
    // Every item hears that somebody's subscription changed, and for all but one of them nothing has.
    // Without this they would all plop at once.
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

    let spring = [CASpringAnimation animationWithKeyPath:@"transform"];
    spring.mass = kBadgeSpringMass;
    spring.stiffness = kBadgeSpringStiffness;
    spring.damping = kBadgeSpringDamping;
    spring.initialVelocity = kBadgeSpringInitialVelocity;

    let scales = CCNBadgeSpringSamples(spring.settlingDuration, NSWidth(self.bounds));
    let transforms = [NSMutableArray arrayWithCapacity:scales.count];
    for (NSNumber *scale in scales) {
        [transforms addObject:[NSValue valueWithCATransform3D:CCNScaleAboutCentre(self.bounds.size, scale.doubleValue)]];
    }

    let travel = [CAKeyframeAnimation animationWithKeyPath:@"transform"];
    travel.values = (visible ? transforms : transforms.reverseObjectEnumerator.allObjects);
    travel.duration = CCNBadgeSpringDuration(spring.settlingDuration, scales.count);
    travel.calculationMode = kCAAnimationLinear;
    travel.fillMode = kCAFillModeForwards;
    travel.removedOnCompletion = NO;

    @weakify(self);
    [CATransaction begin];
    [CATransaction setCompletionBlock:^{
        @strongify(self);

        // What it was asked for last is what it ends up as. An animation interrupted half way by a row
        // being recycled would otherwise leave a mark on a podcast nobody subscribes to.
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


@interface CCNChannelGridItemView ()
@property (nonatomic, strong) NSView *imageContainer;
@property (nonatomic, strong) NSImageView *imageView;
@property (nonatomic, strong) NSView *subscriptionBadge;
@property (nonatomic, strong) NSTextField *textField;
@property (nonatomic, strong) NSTextField *channelStatusLabel;
@end

@implementation CCNChannelGridItemView

- (instancetype)init {
    self = [super init];
    if (!self) return nil;

    self.wantsLayer = YES;
    self.translatesAutoresizingMaskIntoConstraints = NO;
    self.layer.cornerRadius = kCCNCornerRadius;

    // The subscription badge hangs over the top right corner, and a collection view clips an item's
    // view to its own bounds unless it is told otherwise. Nothing here draws to the edges, so there is
    // nothing else for the clipping to hold in.
    self.clipsToBounds = NO;

    [self setupUI];

    return self;
}

- (void)setupUI {
    let imageContainer = NSView.new;
    imageContainer.translatesAutoresizingMaskIntoConstraints = NO;
    imageContainer.layer.cornerRadius = kCCNCornerRadius;
    imageContainer.shadow = nil;
    imageContainer.layer.masksToBounds = NO;
    imageContainer.backgroundColor = NSColor.clearColor;
    self.imageContainer = imageContainer;
    [self addSubview:self.imageContainer];


    self.imageView = NSImageView.podliveRoundedImageView;
    [self.imageContainer addSubview:self.imageView];


    let textField = NSTextField.podliveLabel;
    textField.maximumNumberOfLines = 2;
    textField.font = [NSFont fontWithName:NSFont.podliveRegularFontName size:13.0];
    self.textField = textField;
    [self addSubview:self.textField];


    let channelStatusLabel = NSTextField.podliveLabel;
    channelStatusLabel.textColor = [NSColor.controlTextColor colorWithAlphaComponent:0.42];
    channelStatusLabel.alignment = NSTextAlignmentCenter;
    channelStatusLabel.font = [NSFont fontWithName:NSFont.podliveRegularFontName size:13.0];
    self.channelStatusLabel = channelStatusLabel;
    [self addSubview:self.channelStatusLabel];


    // Added last and beside the container rather than inside it, so it stays on top of the overlay that
    // appears whilst the pointer rests on the cover.
    let symbol = [NSImage subscriptionSymbolNamed:@"hand.thumbsup.circle.fill"
                                        pointSize:kCCNSubscribeBadgePointSize
                                      description:NSLocalizedString(@"Subscribed podcast", @"Grid item badge")];
    let subscriptionBadge = [[CCNSubscriptionBadgeView alloc] initWithSymbol:symbol];
    subscriptionBadge.hidden = YES;
    self.subscriptionBadge = subscriptionBadge;
    [self addSubview:self.subscriptionBadge];
}

/** Shows or hides the subscription badge, growing it out of its middle where asked to animate. */
- (void)setSubscriptionBadgeVisible:(BOOL)visible animated:(BOOL)animated {
    [(CCNSubscriptionBadgeView *)self.subscriptionBadge setVisible:visible animated:animated];
}

// The rounding is asked of the window rather than taken from a constant, because the window's own
// corner is what it follows and that differs between versions of macOS. A view has no window whilst it
// is being built, so this is the first moment it can be answered.
- (void)layout {
    [super layout];

    let cornerRadius = CCNGridItemCornerRadius(self.window);

    self.layer.cornerRadius = cornerRadius;
    self.imageContainer.layer.cornerRadius = cornerRadius;
    self.imageView.layer.cornerRadius = cornerRadius;
}

// MARK: - Whilst another window is in front

// The whole item loses its colour, artwork and the mark on its corner alike, rather than the picture
// alone: a coloured badge over a grey cover is the one thing that would still be shouting.
- (void)viewDidMoveToWindow {
    [super viewDidMoveToWindow];

    [self desaturateWhilstWindowIsInactive];
}

// MARK: - Auto Layout

- (void)updateConstraints {
    var constraints = NSMutableArray.new;

    [constraints addObjectsFromArray:@[
        [self.imageView.centerXAnchor constraintEqualToAnchor:self.imageView.superview.centerXAnchor],
        [self.imageView.topAnchor constraintEqualToAnchor:self.imageView.superview.topAnchor],
        [self.imageView.widthAnchor constraintEqualToAnchor:self.imageView.superview.widthAnchor],
        [self.imageView.heightAnchor constraintEqualToAnchor:self.imageView.widthAnchor],

        [self.textField.topAnchor constraintEqualToAnchor:self.imageContainer.bottomAnchor constant:kLabelTopConstraintConstant],
        [self.textField.leftAnchor constraintEqualToAnchor:self.textField.superview.leftAnchor],
        [self.textField.rightAnchor constraintEqualToAnchor:self.textField.superview.rightAnchor],

        [self.channelStatusLabel.topAnchor constraintEqualToAnchor:self.textField.bottomAnchor],
        [self.channelStatusLabel.leftAnchor constraintEqualToAnchor:self.channelStatusLabel.superview.leftAnchor],
        [self.channelStatusLabel.rightAnchor constraintEqualToAnchor:self.channelStatusLabel.superview.rightAnchor],

        // It hangs over the two edges it sits on. The grid is clipped that much further out than the
        // covers reach, so the badge on the last column keeps its whole circle.
        [self.subscriptionBadge.rightAnchor constraintEqualToAnchor:self.imageView.rightAnchor
                                                           constant:kCCNSubscribeBadgeOverhang],
        [self.subscriptionBadge.topAnchor constraintEqualToAnchor:self.imageView.topAnchor
                                                         constant:-kCCNSubscribeBadgeOverhang],

        [self.imageContainer.topAnchor constraintEqualToAnchor:self.imageContainer.superview.topAnchor],
        [self.imageContainer.centerXAnchor constraintEqualToAnchor:self.imageContainer.superview.centerXAnchor],
        [self.imageContainer.widthAnchor constraintEqualToAnchor:self.imageContainer.superview.widthAnchor],
        [self.imageContainer.heightAnchor constraintEqualToAnchor:self.imageContainer.widthAnchor],
    ]];

    if (self.controlView) {
        [constraints addObjectsFromArray:@[
            [self.controlView.topAnchor constraintEqualToAnchor:self.controlView.superview.topAnchor],
            [self.controlView.leftAnchor constraintEqualToAnchor:self.controlView.superview.leftAnchor],
            [self.controlView.rightAnchor constraintEqualToAnchor:self.controlView.superview.rightAnchor],
            [self.controlView.bottomAnchor constraintEqualToAnchor:self.controlView.superview.bottomAnchor],
        ]];
    }
    [NSLayoutConstraint activateConstraints:constraints];
    constraints = nil;

    [super updateConstraints];
}

@end
