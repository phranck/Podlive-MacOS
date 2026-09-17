//
//  Created by Frank Gregor on 28/02/2017.
//  Copyright © 2017 cocoa:naut. All rights reserved.
//

#import "CCNChannelGridItemControlView.h"
#import "CCNPlayerPlayPauseButton.h"
#import "CCNChannel.h"

#import "NSButton+Tools.h"
#import "NSColor+Podlive.h"
#import "NSImage+Podlive.h"
#import "PFUser+Podlive.h"
#import "NSImage+Tools.h"
#import "NSView+Podlive.h"

static const CGFloat kOverlayHeight = 55.0;

@interface CCNChannelGridItemControlView ()
@property (nonatomic, strong) CCNPlayerPlayPauseButton *playPauseButton;
@property (nonatomic, strong) NSButton *subscribeButton;
@property (nonatomic, readonly) NSRect bottomOverlay;
@end

@implementation CCNChannelGridItemControlView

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
    let playPauseButton = [CCNPlayerPlayPauseButton buttonWithSize:NSMakeSize(52.0, 52.0) actionHandler:nil];
    playPauseButton.borderWidth = 1.0;
    playPauseButton.layer.cornerRadius = playPauseButton.bounds.size.width/2;
    playPauseButton.layer.backgroundColor = [NSColor colorWithCalibratedWhite:0 alpha:0.65].CGColor;
    _playPauseButton = playPauseButton;
    [self addSubview:_playPauseButton];


    // Large enough to hold the symbol at its point size without clipping it.
    let buttonSize = NSMakeSize(48.0, 48.0);
    let subscribeButton = [NSButton buttonWithImage:nil actionHandler:nil];
    subscribeButton.translatesAutoresizingMaskIntoConstraints = NO;
    subscribeButton.alternateImage = nil;
    subscribeButton.bordered   = NO;
    subscribeButton.frame = NSMakeRect(0, 0, buttonSize.width, buttonSize.height);
    self.subscribeButton = subscribeButton;
    [self addSubview:self.subscribeButton];
}

- (void)setupNotifications {
    let nc = NSNotificationCenter.defaultCenter;

    [nc addObserver:self selector:@selector(performPlayPauseButtonOnState:)             name:CCNPlayerDidStartPlayingNotification       object:nil];
    [nc addObserver:self selector:@selector(performPlayPauseButtonOnState:)             name:CCNPlayerDidResumePlayingNotification      object:nil];
    [nc addObserver:self selector:@selector(performPlayPauseButtonOffState:)            name:CCNPlayerDidPausePlayingNotification       object:nil];
    [nc addObserver:self selector:@selector(performPlayPauseButtonOffState:)            name:CCNPlayerDidStopPlayingNotification        object:nil];
    [nc addObserver:self selector:@selector(handlePlayerDidChangedChannelNotification:) name:CCNPlayerDidChangedChannelNotification     object:nil];
    [nc addObserver:self selector:@selector(handleChannelSubscriptionUpdatedNotification:) name:CCNChannelSubscriptionUpdatedNotification object:nil];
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
//
// A rim round the symbol rather than a shape behind it, so it stays a mark on the cover and not a
// button stuck onto it, whilst staying legible on artwork of any colour.
- (void)updateSubscribeButton {
    let isSubscribed = [PFUser.currentUser isSubscribedToChannel:self.channel];
    let symbolName = (isSubscribed ? @"hand.thumbsdown.circle.fill" : @"hand.thumbsup.circle.fill");
    let description = (isSubscribed
                       ? NSLocalizedString(@"Unsubscribe from this podcast", @"Grid item overlay symbol")
                       : NSLocalizedString(@"Subscribe to this podcast", @"Grid item overlay symbol"));

    // Two colours, because the symbol is a thumb inside a filled circle: the thumb takes the first and
    // the circle the second. One colour would paint both and the thumb would vanish into the circle.
    self.subscribeButton.image = [NSImage outlinedSymbolNamed:symbolName
                                                    pointSize:kCCNSubscribeSymbolPointSize
                                                   fillColors:@[ NSColor.whiteColor, NSColor.subscriptionColor ]
                                                 outlineColor:NSColor.whiteColor
                                                 outlineWidth:kCCNSubscribeOutlineWidth
                                                  description:description];
    self.subscribeButton.toolTip = description;
}

// MARK: - Notifications

- (void)performPlayPauseButtonOnState:(NSNotification *)note {
    CCNChannel *playingChannel = note.userInfo[kUserInfoPlayingChannelKey];
    if ([playingChannel isEqual:self.channel]) {
        self.playPauseButton.state = NSControlStateValueOn;
    }
}

- (void)performPlayPauseButtonOffState:(NSNotification *)note {
    CCNChannel *playingChannel = note.userInfo[kUserInfoPlayingChannelKey];
    if ([playingChannel isEqual:self.channel]) {
        self.playPauseButton.state = NSControlStateValueOff;
    }
}

- (void)handlePlayerDidChangedChannelNotification:(NSNotification *)note {
    CCNChannel *playingChannel = note.userInfo[kUserInfoPlayingChannelKey];
    CCNChannel *replacedChannel = note.userInfo[kUserInfoReplacedChannelKey];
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

- (void)setChannel:(CCNChannel *)channel {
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
