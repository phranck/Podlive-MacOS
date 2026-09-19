//
//  Created by Frank Gregor on 28/02/2017.
//  Copyright © 2017 cocoa:naut. All rights reserved.
//

#import "LWChannelGridItemControlView.h"
#import "LWPlayerPlayPauseButton.h"
#import "LWChannel.h"

#import "NSButton+Tools.h"
#import "NSColor+Podlive.h"
#import "NSImage+Podlive.h"
#import "PFUser+Podlive.h"
#import "NSImage+Tools.h"
#import "NSView+Podlive.h"

static const CGFloat kOverlayHeight = 55.0;

@interface LWChannelGridItemControlView ()
@property (nonatomic, strong) LWPlayerPlayPauseButton *playPauseButton;
@property (nonatomic, strong) NSButton *subscribeButton;
@property (nonatomic, readonly) NSRect bottomOverlay;
@end

@implementation LWChannelGridItemControlView

- (instancetype)init {
    self = [super init];
    if (!self) return nil;

    self.translatesAutoresizingMaskIntoConstraints = NO;
    self.wantsLayer = YES;

    [self setupUI];
    [self setupConstraints];
    [self setupNotifications];

    return self;
}

- (void)dealloc {
    // A control view is built on mouse enter and torn down on mouse exit, so every hover over the
    // grid would otherwise add another set of registrations that outlives the view.
    [NSNotificationCenter.defaultCenter removeObserver:self];
}

- (void)setupUI {
    let playPauseButton = [LWPlayerPlayPauseButton buttonWithSize:NSMakeSize(52.0, 52.0) actionHandler:nil];
    playPauseButton.borderWidth = 1.0;
    playPauseButton.layer.cornerRadius = playPauseButton.bounds.size.width/2;
    playPauseButton.layer.backgroundColor = [NSColor colorWithCalibratedWhite:0 alpha:0.65].CGColor;
    _playPauseButton = playPauseButton;
    [self addSubview:_playPauseButton];


    // Large enough to hold the symbol at its point size without clipping it.
    let buttonSize = NSMakeSize(48.0, 48.0);

    // The symbol goes on with the button rather than after it. NSButton rejects a nil image, and the
    // layout below sits the button by the height of what it shows.
    let subscribeButton = [NSButton buttonWithImage:self.subscribeSymbol actionHandler:nil];
    subscribeButton.translatesAutoresizingMaskIntoConstraints = NO;
    subscribeButton.toolTip    = self.subscribeActionDescription;
    subscribeButton.bordered   = NO;
    subscribeButton.frame = NSMakeRect(0, 0, buttonSize.width, buttonSize.height);
    self.subscribeButton = subscribeButton;
    [self addSubview:self.subscribeButton];
}

- (void)setupNotifications {
    let nc = NSNotificationCenter.defaultCenter;

    [nc addObserver:self selector:@selector(performPlayPauseButtonOnState:)             name:LWPlayerDidStartPlayingNotification       object:nil];
    [nc addObserver:self selector:@selector(performPlayPauseButtonOnState:)             name:LWPlayerDidResumePlayingNotification      object:nil];
    [nc addObserver:self selector:@selector(performPlayPauseButtonOffState:)            name:LWPlayerDidPausePlayingNotification       object:nil];
    [nc addObserver:self selector:@selector(performPlayPauseButtonOffState:)            name:LWPlayerDidStopPlayingNotification        object:nil];
    [nc addObserver:self selector:@selector(handlePlayerDidChangedChannelNotification:) name:LWPlayerDidChangedChannelNotification     object:nil];
    [nc addObserver:self selector:@selector(handleChannelSubscriptionUpdatedNotification:) name:LWChannelSubscriptionUpdatedNotification object:nil];
}

- (void)setupConstraints {
    [NSLayoutConstraint activateConstraints:@[
        [self.playPauseButton.centerXAnchor constraintEqualToAnchor:self.playPauseButton.superview.centerXAnchor],
        [self.playPauseButton.centerYAnchor constraintEqualToAnchor:self.playPauseButton.superview.centerYAnchor constant:-kOuterEdgeMargin],
        [self.playPauseButton.widthAnchor constraintEqualToConstant:self.playPauseButton.buttonSize.width],
        [self.playPauseButton.heightAnchor constraintEqualToAnchor:self.playPauseButton.widthAnchor],

        [self.subscribeButton.centerXAnchor constraintEqualToAnchor:self.subscribeButton.superview.centerXAnchor],
        [self.subscribeButton.bottomAnchor constraintEqualToAnchor:self.subscribeButton.superview.bottomAnchor constant:-(self.bottomOverlay.size.height - self.subscribeButton.image.size.height)/3],
        [self.subscribeButton.widthAnchor constraintEqualToConstant:NSWidth(self.subscribeButton.frame)],
        [self.subscribeButton.heightAnchor constraintEqualToAnchor:self.subscribeButton.widthAnchor],
    ]];
}

// The button offers the action that is available rather than the state it is in: a thumb up whilst the
// podcast is not subscribed, a thumb down whilst it is.
- (NSString *)subscribeActionDescription {
    return ([PFUser.currentUser isSubscribedToChannel:self.channel]
            ? NSLocalizedString(@"Unsubscribe from this podcast", @"Grid item overlay symbol")
            : NSLocalizedString(@"Subscribe to this podcast", @"Grid item overlay symbol"));
}

// The mark rather than a shape behind it, so it stays something laid on the cover and not a button
// stuck onto it.
- (NSImage *)subscribeSymbol {
    let isSubscribed = [PFUser.currentUser isSubscribedToChannel:self.channel];
    let symbolName = (isSubscribed ? @"hand.thumbsdown.fill" : @"hand.thumbsup.fill");

    // White whatever the appearance, and the width the badge on the corner carries, so the two marks on
    // one cover are plainly the same thing at two sizes.
    return [NSImage circledSymbolNamed:symbolName
                              diameter:kLWSubscribeButtonDiameter
                        glyphPointSize:kLWSubscribeButtonGlyphPointSize
                             fillColor:NSColor.subscriptionColor
                              rimColor:NSColor.whiteColor
                              rimWidth:kLWGridItemBadgeOutlineWidth
                           description:self.subscribeActionDescription];
}

- (void)updateSubscribeButton {
    self.subscribeButton.image = self.subscribeSymbol;
    self.subscribeButton.toolTip = self.subscribeActionDescription;
}

// MARK: - Notifications

- (void)performPlayPauseButtonOnState:(NSNotification *)note {
    LWChannel *playingChannel = note.userInfo[kUserInfoPlayingChannelKey];
    if ([playingChannel isEqual:self.channel]) {
        self.playPauseButton.state = NSControlStateValueOn;
    }
}

- (void)performPlayPauseButtonOffState:(NSNotification *)note {
    LWChannel *playingChannel = note.userInfo[kUserInfoPlayingChannelKey];
    if ([playingChannel isEqual:self.channel]) {
        self.playPauseButton.state = NSControlStateValueOff;
    }
}

- (void)handlePlayerDidChangedChannelNotification:(NSNotification *)note {
    LWChannel *playingChannel = note.userInfo[kUserInfoPlayingChannelKey];
    LWChannel *replacedChannel = note.userInfo[kUserInfoReplacedChannelKey];
    if ([replacedChannel isEqual:self.channel]) {
        self.playPauseButton.state = NSControlStateValueOff;
    }
    else if([playingChannel isEqual:self.channel]) {
        self.playPauseButton.state = NSControlStateValueOn;
    }
}

- (void)handleChannelSubscriptionUpdatedNotification:(NSNotification *)note {
    [self updateSubscribeButton];
}

// MARK: - Custom Accessors

- (void)setChannel:(LWChannel *)channel {
    _channel = channel;
    self.playPauseButton.hidden = !channel.isLive;
    [self updateSubscribeButton];
}

- (void)setNeedsDisplay:(BOOL)needsDisplay {
    [super setNeedsDisplay:needsDisplay];
    self.playPauseButton.hidden = !self.channel.isLive;
}

- (NSRect)bottomOverlay {
    return NSMakeRect(NSMinX(self.bounds), NSMinY(self.bounds), NSWidth(self.bounds), kOverlayHeight);
}

// MARK: - NSView

- (void)drawRect:(NSRect)dirtyRect {
    NSColor* topGradientColor = [NSColor colorWithRed: 0 green: 0 blue: 0 alpha: 0];
    NSColor* middleGradientColor = [NSColor colorWithRed: 0 green: 0 blue: 0 alpha: 0.5];
    NSColor* bottomGradientColor = [NSColor colorWithRed: 0 green: 0 blue: 0 alpha: 0.85];
    NSColor* overlayGradientColor = [NSColor colorWithRed: 0 green: 0 blue: 0 alpha: 0.12];
    NSColor* overlayGradientColor2 = [NSColor colorWithRed: 0 green: 0 blue: 0 alpha: 0.3];

    //// Gradient Declarations
    NSGradient* overlayGradient = [[NSGradient alloc] initWithColorsAndLocations:
                                   bottomGradientColor, 0.10,
                                   [bottomGradientColor blendedColorWithFraction: 0.5 ofColor: middleGradientColor], 0.19,
                                   middleGradientColor, 0.28,
                                   [middleGradientColor blendedColorWithFraction: 0.5 ofColor: overlayGradientColor2], 0.36,
                                   overlayGradientColor2, 0.47,
                                   overlayGradientColor, 0.71,
                                   topGradientColor, 0.96, nil];

    //// overlay Drawing
    CGFloat overlayCornerRadius = self.superview.layer.cornerRadius;
    NSRect overlayRect = NSMakeRect(NSMinX(self.bottomOverlay), NSMinY(self.bottomOverlay), NSWidth(self.bottomOverlay), kOverlayHeight);
    NSRect overlayInnerRect = NSInsetRect(overlayRect, overlayCornerRadius, overlayCornerRadius);
    NSBezierPath* overlayPath = [NSBezierPath bezierPath];
    [overlayPath appendBezierPathWithArcWithCenter: NSMakePoint(NSMinX(overlayInnerRect), NSMinY(overlayInnerRect)) radius: overlayCornerRadius startAngle: 180 endAngle: 270];
    [overlayPath appendBezierPathWithArcWithCenter: NSMakePoint(NSMaxX(overlayInnerRect), NSMinY(overlayInnerRect)) radius: overlayCornerRadius startAngle: 270 endAngle: 360];
    [overlayPath lineToPoint: NSMakePoint(NSMaxX(overlayRect), NSMaxY(overlayRect))];
    [overlayPath lineToPoint: NSMakePoint(NSMinX(overlayRect), NSMaxY(overlayRect))];
    [overlayPath closePath];
    [overlayGradient drawInBezierPath: overlayPath angle: 90];
}

@end
