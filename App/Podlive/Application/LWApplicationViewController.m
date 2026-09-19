//
//  Created by Frank Gregor on 30/04/16.
//  Copyright © 2016 cocoa:naut. All rights reserved.
//

#import "LWApplicationDelegate.h"
#import "LWApplicationViewController.h"
#import "LWChannelGridViewController.h"
#import "LWChannelGridFlowLayout.h"
#import "LWPlayerViewController.h"
#import "LWUserInfoViewController.h"
#import "LWAuthViewController.h"
#import "LWLoginLogoutButton.h"
#import "LWSegmentedControl.h"
#import "LWToolbarPillView.h"
#import "LWToolbarSymbolView.h"

#import "LWPreferencesWindowController.h"

#import "NSAppearance+Podlive.h"
#import "NSApplication+MainMenu.h"
#import "NSApplication+Tools.h"
#import "NSColor+Podlive.h"
#import "NSImage+Podlive.h"
#import "NSImage+Tools.h"
#import "NSString+UILabels.h"
#import "NSView+Podlive.h"
#import "NSViewController+Podlive.h"
#import "NSWindow+Podlive.h"

#import "PFUser+Podlive.h"


typedef void(^LWLoginLogoutButtonAction)(__kindof NSButton *actionButton);



// How finely the player's arrival is handed to Core Animation. At this many the step between two
// samples is under a tenth of a point, which is less than a screen can draw.
static const NSUInteger kPlayerArrivalSampleCount = 240;

#pragma mark - LWToolbarSearchControl

// Open, the control is wide enough for a podcast name and still leaves a gap between itself and the
// filter it grows towards. Shut, it is as wide as it is tall, which is what makes it a round button.
static const CGFloat kToolbarSearchOpenWidth    = 185.0;
static const CGFloat kSearchSymbolLeftInset     = 10.0;
static const CGFloat kSearchTextGap             = 8.0;

static NSString *const kSearchSymbolName = @"waveform.badge.magnifyingglass";

/**
 The round button in the title bar that opens sideways into a search field.

 Shut it holds nothing but its symbol, and the text field is not on screen at all. A click on it, or
 Command-F, widens it and brings the field with it.

 It draws itself rather than being an NSSearchField, because a search field brings its own bezel, which
 on this system is glass, and its own idea of how wide it is, which is two points either side of
 whatever it is asked for. Neither leaves a circle that matches the pills beside it.
 */
@interface LWToolbarSearchControl : NSButton

@property (nonatomic, readonly, getter=isOpen) BOOL open;

/** Where what is typed goes. It is hidden whilst the control is shut. */
@property (nonatomic, readonly) NSTextField *textField;

/** Opens the control and puts the caret in the field. */
- (void)beginSearchInteraction;

/** Shuts it again, or opens it without the caret following. */
- (void)setOpen:(BOOL)open animated:(BOOL)animated;

@end


@interface LWToolbarSearchControl ()
@property (nonatomic, strong) NSLayoutConstraint *widthConstraint;
@property (nonatomic, strong) NSImage *symbol;
@property (nonatomic, assign) NSRect symbolInk;
@property (nonatomic, strong) NSTrackingArea *tracker;
@property (nonatomic, assign, getter=isMouseHovered) BOOL mouseHovered;
@property (nonatomic, strong) LWToolbarPillView *pill;
@property (nonatomic, strong) LWToolbarPillView *hoverPill;
@property (nonatomic, strong) LWToolbarSymbolView *symbolView;

// Whilst it is opening, the width is stepped once per frame rather than handed to an animator.
@property (nonatomic, strong) CADisplayLink *openingLink;
@property (nonatomic, assign) CFTimeInterval openingBegan;
@property (nonatomic, assign) CGFloat openingFromWidth;
@property (nonatomic, copy) void (^openingCompletion)(void);
@end

@implementation LWToolbarSearchControl

- (instancetype)init {
    self = [super initWithFrame:NSZeroRect];
    if (!self) return nil;

    self.translatesAutoresizingMaskIntoConstraints = NO;

    // A button rather than a plain view, and the difference is not cosmetic. A toolbar wraps an item
    // holding a plain view in a glass platter of its own, which is a capsule two points taller than
    // the item and drawn behind whatever the item draws. Around a round button that capsule reads as
    // an egg. An item holding a button is left alone, which is why the avatar has never had one.
    self.bordered = NO;
    self.title = @"";

    // Two of them, because the surface a chosen control stands on and the one the pointer leaves behind
    // it are different materials: the glass cannot be shown at half its weight.
    _hoverPill = [LWToolbarPillView pillViewWithStyle:LWToolbarPillStyleHover];
    _hoverPill.hidden = YES;
    [self addSubview:_hoverPill];

    _pill = [LWToolbarPillView pillViewWithStyle:LWToolbarPillStyleSelection];
    _pill.hidden = YES;
    [self addSubview:_pill];

    _symbolView = [LWToolbarSymbolView symbolViewNamed:kSearchSymbolName
                                              inkHeight:kLWToolbarSymbolInkHeight
                                                  color:NSColor.labelColor
                                            description:NSLocalizedString(@"Search podcasts", @"Search Field Placeholder")];
    [self addSubview:_symbolView];

    let textField = NSTextField.new;
    textField.bezeled = NO;
    textField.drawsBackground = NO;
    textField.focusRingType = NSFocusRingTypeNone;
    textField.font = [NSFont systemFontOfSize:NSFont.systemFontSize];
    // Dimmer than the placeholder colour a text field reaches for on its own, so it sits behind the
    // symbol rather than beside it in weight.
    textField.placeholderAttributedString = [[NSAttributedString alloc]
        initWithString:NSLocalizedString(@"Search podcasts", @"Search Field Placeholder")
            attributes:@{ NSForegroundColorAttributeName: NSColor.tertiaryLabelColor,
                          NSFontAttributeName: [NSFont systemFontOfSize:NSFont.systemFontSize] }];
    textField.hidden = YES;
    _textField = textField;
    [self addSubview:textField];

    self.widthConstraint = [self.widthAnchor constraintEqualToConstant:kLWToolbarItemHeight];
    [NSLayoutConstraint activateConstraints:@[
        self.widthConstraint,
        [self.heightAnchor constraintEqualToConstant:kLWToolbarItemHeight]
    ]];

    [self rebuildSymbol];

    return self;
}

// MARK: - Opening and shutting

- (void)beginSearchInteraction {
    if (self.isOpen) {
        [self.window makeFirstResponder:self.textField];
        return;
    }

    // The field comes in at the end rather than travelling with the animation: it has nowhere to sit
    // whilst the pill is still a circle, and a view that is hidden cannot take the caret.
    @weakify(self);
    [self setOpen:YES animated:YES completion:^{
        @strongify(self);
        self.textField.hidden = NO;
        [self.window makeFirstResponder:self.textField];
    }];
}

- (void)setOpen:(BOOL)open animated:(BOOL)animated {
    [self setOpen:open animated:animated completion:nil];
}

- (void)setOpen:(BOOL)open animated:(BOOL)animated completion:(void (^)(void))completion {
    if (_open == open) {
        if (completion) {
            completion();
        }
        return;
    }

    _open = open;
    [self updatePillOpacity];

    // Shutting whilst it is still opening drops what was to happen once it had opened, which is the
    // caret going into a field that is on its way off screen again.
    [self endOpening];

    if (!open) {
        self.textField.hidden = YES;
    }

    let targetWidth = (open ? kToolbarSearchOpenWidth : kLWToolbarItemHeight);

    if (!animated) {
        self.widthConstraint.constant = targetWidth;
        if (completion) {
            completion();
        }
        return;
    }

    if (open) {
        [self beginOpeningWithCompletion:completion];
        return;
    }

    @weakify(self);
    [NSAnimationContext runAnimationGroup:^(NSAnimationContext *context) {
        context.duration = kLWDepartureDuration;
        context.timingFunction = LWDepartureCurve();

        @strongify(self);
        self.widthConstraint.animator.constant = targetWidth;

    } completionHandler:completion];
}

// It opens on the same spring the player rises on, and for the same reason it cannot be handed to an
// animator: what travels here is the width, and a constraint stops dead at its new value. So the
// constant is stepped in time with the display instead.
- (void)beginOpeningWithCompletion:(void (^)(void))completion {
    self.openingFromWidth = self.widthConstraint.constant;
    self.openingBegan = 0.0;
    self.openingCompletion = completion;

    self.openingLink = [self displayLinkWithTarget:self selector:@selector(stepOpening:)];
    [self.openingLink addToRunLoop:NSRunLoop.currentRunLoop forMode:NSRunLoopCommonModes];
}

- (void)stepOpening:(CADisplayLink *)link {
    if (self.openingBegan == 0.0) {
        self.openingBegan = link.timestamp;
    }

    let elapsed = link.timestamp - self.openingBegan;
    let settled = (elapsed >= kLWArrivalDuration);
    let remainder = (settled ? 0.0 : LWArrivalRemainder(elapsed));

    self.widthConstraint.constant = kToolbarSearchOpenWidth - ((kToolbarSearchOpenWidth - self.openingFromWidth) * remainder);

    // The field comes in the moment the pill first has room for it, which is a good deal before the
    // spring has stopped moving: what is left by then is the overshoot coming back, and text that
    // rides that back in reads better than a caret arriving a third of a second after the click.
    if (remainder <= 0.0 && self.openingCompletion) {
        let completion = self.openingCompletion;
        self.openingCompletion = nil;
        completion();
    }

    if (settled) {
        [self endOpening];
    }
}

- (void)endOpening {
    [self.openingLink invalidate];
    self.openingLink = nil;
    self.openingCompletion = nil;
}

// A symbol holds the colour it was made with, so it is built again whenever the appearance changes
// rather than once and for all. Where its ink sits inside it is measured at the same time, because
// that is what the drawing below centres and it costs a bitmap to find out.
- (void)rebuildSymbol {
    self.symbol = self.symbolView.image;
    self.symbolInk = self.symbol.inkBounds;

    [self setNeedsLayout:YES];
    [self setNeedsDisplay:YES];
}

- (void)viewDidChangeEffectiveAppearance {
    [super viewDidChangeEffectiveAppearance];

    [self rebuildSymbol];
}

- (void)mouseDown:(NSEvent *)event {
    [self beginSearchInteraction];
}

// MARK: - Layout and drawing

// The symbol sits in the middle of the button whilst it is one, and against the left edge once there
// is a field beside it. In between it follows the width, so it slides across rather than jumping.
//
// What gets placed is the ink rather than the image around it. This symbol's ink stands a point higher
// in its image than it does low, and centring the image therefore leaves a point more space under the
// glyph than over it, which is enough to make a round button read as an egg.
- (NSRect)symbolRect {
    let travel = kToolbarSearchOpenWidth - kLWToolbarItemHeight;
    let progress = MIN(MAX((travel > 0.0 ? (NSWidth(self.bounds) - kLWToolbarItemHeight) / travel : 0.0), 0.0), 1.0);

    let centredInkX = NSMidX(self.bounds);
    let insetInkX = NSMinX(self.bounds) + kSearchSymbolLeftInset + NSWidth(self.symbolInk) / 2;
    let inkCentre = NSMakePoint(centredInkX + ((insetInkX - centredInkX) * progress), NSMidY(self.bounds));

    return NSMakeRect(inkCentre.x - NSMidX(self.symbolInk),
                      inkCentre.y - NSMidY(self.symbolInk),
                      self.symbol.size.width,
                      self.symbol.size.height);
}

// Where the ink ends, which is what the field beside it keeps its distance from.
- (CGFloat)symbolInkMaxX {
    return NSMinX(self.symbolRect) + NSMaxX(self.symbolInk);
}

// The field is given the height its line needs and no more, so centring the box centres the text. It
// is laid out on every pass, which is what carries it along whilst the pill is still widening.
- (void)layout {
    [super layout];

    let radius = NSHeight(self.bounds) / 2;
    self.pill.frame = self.bounds;
    self.pill.cornerRadius = radius;
    self.hoverPill.frame = self.bounds;
    self.hoverPill.cornerRadius = radius;
    self.symbolView.frame = self.symbolRect;

    // Still wider than a button means it is on its way in or out, and the surface travels with it.
    // Hidden the moment the field gave up the caret, it would vanish whilst the symbol slid back alone.
    let travelling = (NSWidth(self.bounds) > kLWToolbarItemHeight + 0.5);
    self.pill.hidden = !(self.isOpen || travelling);
    self.hoverPill.hidden = (self.isOpen || travelling || !self.isMouseHovered);

    let lineHeight = ceil(self.textField.font.ascender - self.textField.font.descender + self.textField.font.leading);
    let originX = self.symbolInkMaxX + kSearchTextGap;
    let maxX = NSMaxX(self.bounds) - kSearchSymbolLeftInset;

    self.textField.frame = NSMakeRect(originX,
                                      NSMidY(self.bounds) - lineHeight / 2,
                                      MAX(0.0, maxX - originX),
                                      lineHeight);
}

// The same pill the filter draws, at the same height, so the two read as one row of controls.
// The same surface the filter stands on, under the same rule: a control shows it whilst it is showing
// something rather than offering it. Open, it is showing a search; shut, it is a button, and a button
// answers the pointer rather than standing there as though it had been chosen.
// Which surface shows is decided whilst laying out rather than here, because the control is still
// narrowing when it is no longer open and the surface has to narrow with it.
- (void)updatePillOpacity {
    [self setNeedsLayout:YES];
}

// MARK: - Following the pointer

- (void)updateTrackingAreas {
    [super updateTrackingAreas];

    if (self.tracker) {
        [self removeTrackingArea:self.tracker];
    }

    self.tracker = [[NSTrackingArea alloc] initWithRect:NSZeroRect
                                                options:(NSTrackingActiveInKeyWindow | NSTrackingMouseEnteredAndExited | NSTrackingInVisibleRect)
                                                  owner:self
                                               userInfo:nil];
    [self addTrackingArea:self.tracker];
}

- (void)mouseEntered:(NSEvent *)event {
    self.mouseHovered = YES;
    [self updatePillOpacity];
}

- (void)mouseExited:(NSEvent *)event {
    self.mouseHovered = NO;
    [self updatePillOpacity];
}

@end


@interface LWApplicationViewController () <NSPopoverDelegate, NSToolbarDelegate, NSMenuItemValidation, NSTextFieldDelegate, LWUserInfoViewDelegate>
@property (nonatomic, strong) LWPlayerViewController *playerViewController;
@property (nonatomic, assign, getter=isPlayerBarVisible) BOOL playerBarVisible;
@property (nonatomic, strong) NSLayoutConstraint *playerViewBottomConstraint;
@property (nonatomic, strong) NSLayoutConstraint *playerViewWidthConstraint;
@property (nonatomic, strong) LWChannelGridViewController *gridViewController;

@property (nonatomic, readonly) NSArray<NSString *> *defaultToolbarItemIdentifiers;
@property (nonatomic, readonly) NSArray<NSString *> *selectableToolbarItemIdentifiers;

@property (nonatomic, readonly) LWLoginLogoutButton *authenticateButton;
@property (nonatomic, readonly) LWLoginLogoutButtonAction authenticateButtonLoggedOutStateAction;
@property (nonatomic, readonly) LWLoginLogoutButtonAction authenticateButtonLoggedInStateAction;
@property (nonatomic, strong) LWSegmentedControl *channelFilterControl;
@property (nonatomic, strong) LWToolbarSearchControl *searchControl;

@property (nonatomic, strong) NSPopover *userInfoPopover;
@property (nonatomic, strong) LWUserInfoViewController *userInfoViewController;

@property (nonatomic, strong) NSVisualEffectView *frostedHeader;
@property (nonatomic, strong) NSLayoutConstraint *frostedHeaderBottomConstraint;
@property (nonatomic, assign) CGFloat playerInset;

@property (nullable, nonatomic, strong) id playbackKeyMonitor;
@end

@implementation LWApplicationViewController

- (void)loadView {
    self.view = NSView.new;
    self.view.translatesAutoresizingMaskIntoConstraints = NO;
    self.view.wantsLayer = YES;
}

- (void)viewDidLoad {
    [super viewDidLoad];

    [self setupUI];
    [self setupConstraints];
    [self setupNotifications];
    [self setupPlaybackKey];
    [self showPlayerBarIfSomethingIsPlaying];
}

// The bar is otherwise put up by the notification a podcast sends when it starts, and a window opened
// after that was started from the menu bar never heard it: this controller did not exist at the time.
// So what the player is doing is asked for rather than waited for.
- (void)showPlayerBarIfSomethingIsPlaying {
    let player = LWPlayer.sharedInstance;
    if (!player.currentChannel || player.status == LWPlayerStatusEnded || player.status == LWPlayerStatusUndefined) {
        return;
    }

    [self setPlayerBarVisible:YES];
}

- (void)viewWillAppear {
    [super viewWillAppear];

    let currentUserHasSubscribedChannels = PFUser.currentUser.hasSubscribedChannels;
    [self setChannelFilterCriteria:LWChannelFilterCriteriaSubscribed enabled:currentUserHasSubscribedChannels];
}

// -populateMainWindow in LWApplicationDelegate can put this controller into a freshly built window,
// so the constraint is rebuilt rather than kept: a layout guide belongs to the window it came from.
- (void)viewDidAppear {
    [super viewDidAppear];

    let window = self.view.window;
    if (!window) {
        return;
    }

    self.frostedHeaderBottomConstraint.active = NO;

    let contentLayoutGuide = (NSLayoutGuide *)window.contentLayoutGuide;
    self.frostedHeaderBottomConstraint = [self.frostedHeader.bottomAnchor constraintEqualToAnchor:contentLayoutGuide.topAnchor];
    self.frostedHeaderBottomConstraint.active = YES;

    // The toolbar only exists once the controller is in a window, so which filter is marked is set here
    // rather than whilst the items are built.
    [self showChannelFilterCriteriaAsSelected:LWChannelManager.sharedManager.channelFilterCriteria];
}

// The header is as tall as the title bar because it is pinned to the guide that marks it, and the grid
// takes that height from the header rather than from the window. Asking the window means asking when
// it has settled, and it settles late: it reports zero, then 32, then 52. A header pinned to the guide
// resizes when the guide does, and that resize is what brings us back here.
- (void)viewDidLayout {
    [super viewDidLayout];

    [self.gridViewController setTopInset:NSHeight(self.frostedHeader.frame) bottomInset:self.playerInset];
    [self updatePlayerWidth];
}

- (void)dealloc {
    // -populateMainWindow in LWApplicationDelegate builds a fresh controller whenever the main
    // window is gone, so the registrations of the previous one must go with it.
    [NSNotificationCenter.defaultCenter removeObserver:self];

    if (self.playbackKeyMonitor) {
        [NSEvent removeMonitor:self.playbackKeyMonitor];
    }
}

// MARK: - Setup

- (void)setupUI {
    self.gridViewController = LWChannelGridViewController.viewController;
    [self.view addSubview:self.gridViewController.view];

    // Sits where the title bar is and frosts the podcasts passing behind it, exactly as the player
    // does. It goes in above the grid and below everything else.
    self.frostedHeader = NSView.frostedBackgroundView;
    [self.view addSubview:self.frostedHeader];

    self.playerViewController = LWPlayerViewController.viewController;
    [self addChildViewController:self.playerViewController];
    [self.view addSubview:self.playerViewController.view];
}

- (void)setupNotifications {
    let nc = NSNotificationCenter.defaultCenter;
    [nc addObserver:self selector:@selector(handleLogInSignupNotification:)                 name:LWSignUpSuccessNotification               object:nil];
    [nc addObserver:self selector:@selector(handleLogInSignupNotification:)                 name:LWLogInSuccessNotification                object:nil];
    [nc addObserver:self selector:@selector(handleLogOutNotification:)                      name:LWLogOutNotification                      object:nil];
    [nc addObserver:self selector:@selector(handleChannelSubscriptionUpdatedNotification:)  name:LWChannelSubscriptionUpdatedNotification  object:nil];
    [nc addObserver:self selector:@selector(handlePlayerDidStartPlayingNotification:)       name:LWPlayerDidStartPlayingNotification       object:nil];
    [nc addObserver:self selector:@selector(handlePlayerDidStopPlayingNotification:)        name:LWPlayerDidStopPlayingNotification        object:nil];
}

// MARK: - Auto Layout

- (void)setupConstraints {
    if (!self.playerViewBottomConstraint) {
        self.playerViewBottomConstraint = [self.playerViewController.view.bottomAnchor constraintEqualToAnchor:self.playerViewController.view.superview.bottomAnchor];
        self.playerViewBottomConstraint.constant = kLWPlayerViewHeight;
    }

    // The header's bottom is pinned to the window's content layout guide in -viewDidAppear, which is
    // what makes it exactly as tall as the title bar and keeps it that way.
    [NSLayoutConstraint activateConstraints:@[
        [self.frostedHeader.topAnchor constraintEqualToAnchor:self.frostedHeader.superview.topAnchor],
        [self.frostedHeader.leftAnchor constraintEqualToAnchor:self.frostedHeader.superview.leftAnchor],
        [self.frostedHeader.rightAnchor constraintEqualToAnchor:self.frostedHeader.superview.rightAnchor],

        [self.gridViewController.view.topAnchor constraintEqualToAnchor:self.gridViewController.view.superview.topAnchor],
        [self.gridViewController.view.leftAnchor constraintEqualToAnchor:self.gridViewController.view.superview.leftAnchor],
        [self.gridViewController.view.rightAnchor constraintEqualToAnchor:self.gridViewController.view.superview.rightAnchor],
        [self.gridViewController.view.bottomAnchor constraintEqualToAnchor:self.gridViewController.view.superview.bottomAnchor],
        
        // The player floats clear of the window on three sides rather than sitting flush against it, and
        // it stands in the middle of whatever width is left over.
        [self.playerViewController.view.centerXAnchor constraintEqualToAnchor:self.playerViewController.view.superview.centerXAnchor],
        [self.playerViewController.view.heightAnchor constraintEqualToConstant:kLWPlayerViewHeight],

        self.playerViewBottomConstraint
    ]];

    [self constrainPlayerWidth];
}

// The player follows the window between two widths and stops at both. Stretched wider, the analyser
// spreads its bands across room they were never measured for, and the bar stops reading as a control
// and starts reading as a stripe.
//
// Both bounds come from the grid: the narrower is the window that holds four podcasts across, the wider
// the one that holds five, each less the gap the player keeps at either side.
//
// It is one constraint with a constant that is worked out on every layout pass, rather than a bound
// pair plus a constraint tying the player to the window. That pair reads the same way and is not the
// same thing: a required upper bound on something that hangs off the window's width is an upper bound
// on the window, and the window could not be dragged any wider.
- (CGFloat)playerWidthForWindowWidth:(CGFloat)windowWidth {
    let narrowest = LWGridWindowWidthForColumns(4) - (2 * kOuterEdgeMargin);
    let widest = LWGridWindowWidthForColumns(5) - (2 * kOuterEdgeMargin);

    return MIN(MAX(windowWidth - (2 * kOuterEdgeMargin), narrowest), widest);
}

- (void)constrainPlayerWidth {
    let playerView = self.playerViewController.view;

    self.playerViewWidthConstraint = [playerView.widthAnchor
                                      constraintEqualToConstant:[self playerWidthForWindowWidth:NSWidth(self.view.bounds)]];
    self.playerViewWidthConstraint.active = YES;
}

- (void)updatePlayerWidth {
    let width = [self playerWidthForWindowWidth:NSWidth(self.view.bounds)];
    if (ABS(self.playerViewWidthConstraint.constant - width) < 0.5) {
        return;
    }

    self.playerViewWidthConstraint.constant = width;
}

// MARK: - Custom Accessors

// The segments stand in the order the criteria are numbered, so one is the other's index and no table
// is needed to get from a segment to what it filters by.
- (LWSegmentedControl *)channelFilterControl {
    if (_channelFilterControl) {
        return _channelFilterControl;
    }

    let all = [LWSegmentedControlSegment segmentWithSymbolName:@"square.grid.3x3.topleft.filled"
                                                          label:NSLocalizedString(@"All", @"Toolbar label, every podcast")];

    // A thumb rather than a star, because that is what following is drawn as everywhere else: on a
    // followed cover, on the button that stops following, and where nothing is followed yet.
    let subscribed = [LWSegmentedControlSegment segmentWithSymbolName:@"hand.thumbsup.fill"
                                                                 label:NSLocalizedString(@"Subscribed", @"Toolbar label, the podcasts this account follows")];
    subscribed.enabled = PFUser.currentUser.hasSubscribedChannels;

    @weakify(self);
    _channelFilterControl = [[LWSegmentedControl alloc] initWithSegments:@[ all, subscribed ]];
    [_channelFilterControl setSelectedIndex:LWChannelManager.sharedManager.channelFilterCriteria animated:NO];
    _channelFilterControl.selectionHandler = ^(NSInteger selectedIndex) {
        @strongify(self);
        [self applyChannelFilterCriteria:(LWChannelFilterCriteria)selectedIndex];
    };

    return _channelFilterControl;
}

- (void)setChannelFilterCriteria:(LWChannelFilterCriteria)criteria enabled:(BOOL)enabled {
    if (criteria >= (LWChannelFilterCriteria)self.channelFilterControl.segments.count) {
        return;
    }

    self.channelFilterControl.segments[criteria].enabled = enabled;
    [self.channelFilterControl setNeedsDisplay:YES];
}

- (void)showChannelFilterCriteriaAsSelected:(LWChannelFilterCriteria)criteria {
    [self.channelFilterControl setSelectedIndex:criteria animated:YES];
}

- (LWToolbarSearchControl *)searchControl {
    if (_searchControl) {
        return _searchControl;
    }

    _searchControl = LWToolbarSearchControl.new;
    _searchControl.textField.delegate = self;

    return _searchControl;
}

- (NSArray<NSString *> *)defaultToolbarItemIdentifiers {
    return @[
        NSToolbarFlexibleSpaceItemIdentifier,
        kLWChannelFilterIdentifier,
        NSToolbarFlexibleSpaceItemIdentifier,
        kLWToolbarSearchFieldIdentifier,
        kLWToolbarLoginButtonIdentifier,
    ];
}

- (NSArray<NSString *> *)selectableToolbarItemIdentifiers {
    return @[
        kLWChannelFilterIdentifier,
    ];
}

- (LWLoginLogoutButton *)authenticateButton {
    static dispatch_once_t _onceToken;
    static LWLoginLogoutButton *_button = nil;

    dispatch_once(&_onceToken, ^{
        let user = PFUser.currentUser;
        let placeholder = self.toolbarAvatarPlaceholder;

        _button = [LWLoginLogoutButton
                   buttonWithImage:nil
                   actionHandler:(LWUserManager.sharedManager.userIsAuthenticated ? self.authenticateButtonLoggedInStateAction : self.authenticateButtonLoggedOutStateAction)
        ];
        // Stated rather than taken from the image. An avatar arrives at whatever size the server sent
        // it, and a symbol's picture is larger than the mark drawn in it, so neither says how tall the
        // button belongs in the title bar.
        _button.frame = NSMakeRect(0, 0, kLWToolbarItemHeight, kLWToolbarItemHeight);
        _button.symbolName = (user.email ? kSignedInAvatarSymbolName : kSignedOutAvatarSymbolName);
        _button.accessibilityLabel = (user.email
                                      ? NSLocalizedString(@"Account", @"Toolbar avatar")
                                      : NSLocalizedString(@"Not signed in", @"Toolbar avatar"));

        if (user.email) {
            @weakify(self);
            [LWUserManager.sharedManager avatarImageForUser:user withPlaceholderImage:placeholder completion:^(NSImage *fetchedImage) {
                @strongify(self);
                [self showAvatarImage:fetchedImage orSymbolNamed:kSignedInAvatarSymbolName placeholder:placeholder];
            }];
        }
    });
    return _button;
}

// The fetch answers with the placeholder wherever there is no picture to be had, and a symbol is drawn
// by its mark whilst a photograph is drawn to fill the circle, so the two go to different places.
- (void)showAvatarImage:(NSImage *)image orSymbolNamed:(NSString *)symbolName placeholder:(NSImage *)placeholder {
    if (image == placeholder) {
        [self showAvatarSymbolNamed:symbolName];
        return;
    }

    self.authenticateButton.image = image;
}

// The symbol says whether anybody is signed in, so what it says is what anybody listening is told.
- (void)showAvatarSymbolNamed:(NSString *)symbolName {
    let signedIn = [symbolName isEqualToString:kSignedInAvatarSymbolName];

    self.authenticateButton.symbolName = symbolName;
    self.authenticateButton.accessibilityLabel = (signedIn
                                                  ? NSLocalizedString(@"Account", @"Toolbar avatar")
                                                  : NSLocalizedString(@"Not signed in", @"Toolbar avatar"));
}

// What stands in the avatar's place whilst somebody is signed in and has no picture of their own, and
// whilst nobody is. The question mark says the second on its own, so nothing is tinted red as well.
static NSString *const kSignedInAvatarSymbolName = @"person.circle";
static NSString *const kSignedOutAvatarSymbolName = @"person.crop.circle.badge.questionmark";

// The fetch wants an image to fall back on, and it is only ever compared against what comes back.
- (NSImage *)toolbarAvatarPlaceholder {
    return [NSImage hierarchicalSymbolNamed:kSignedInAvatarSymbolName
                                  inkHeight:kLWToolbarSymbolInkHeight
                                      color:NSColor.secondaryLabelColor
                                description:NSLocalizedString(@"Account", @"Toolbar avatar")];
}

- (LWLoginLogoutButtonAction)authenticateButtonLoggedOutStateAction {
    @weakify(self);
    return ^(NSButton *actionButton) {
        @strongify(self);
        [self showLoginSignupSheet];
    };
}

- (LWLoginLogoutButtonAction)authenticateButtonLoggedInStateAction {
    @weakify(self);
    return ^(NSButton *actionButton) {
        @strongify(self);
        if (self.userInfoPopover) {
            [self closeUserInfoPopover];
        }
        else {
            [self showUserInfoPopover:actionButton];
        }
    };
}

// MARK: - Notifications

- (void)handleLogInSignupNotification:(NSNotification *)note {
    PFUser *user = note.object;
    self.authenticateButton.actionHandler = self.authenticateButtonLoggedInStateAction;

    [self resetSegmentedControlToAvailable];

    let placeholder = self.toolbarAvatarPlaceholder;

    @weakify(self);
    [LWUserManager.sharedManager avatarImageForUser:user withPlaceholderImage:placeholder completion:^(NSImage *fetchedImage) {
        @strongify(self);
        [self showAvatarImage:fetchedImage orSymbolNamed:kSignedInAvatarSymbolName placeholder:placeholder];
    }];
}

- (void)handleLogOutNotification:(NSNotification *)note {
    self.authenticateButton.actionHandler = self.authenticateButtonLoggedOutStateAction;
    [self showAvatarSymbolNamed:kSignedOutAvatarSymbolName];

    [self resetSegmentedControlToAvailable];
}

// Signing in and signing out both put the grid back to every available podcast, because the
// subscribed segment belongs to whoever was signed in a moment ago.
- (void)resetSegmentedControlToAvailable {
    [self showChannelFilterCriteriaAsSelected:LWChannelFilterCriteriaAvailable];
    [self setChannelFilterCriteria:LWChannelFilterCriteriaSubscribed enabled:PFUser.currentUser.hasSubscribedChannels];
    [self applyChannelFilterCriteria:LWChannelFilterCriteriaAvailable];
}

- (void)handleChannelSubscriptionUpdatedNotification:(NSNotification *)note {
    let hasSubscribedChannels = PFUser.currentUser.hasSubscribedChannels;

    [self setChannelFilterCriteria:LWChannelFilterCriteriaSubscribed enabled:hasSubscribedChannels];
    NSApp.subscribedPodcastsMenuItem.enabled = hasSubscribedChannels;
}

- (void)handlePlayerDidStartPlayingNotification:(NSNotification *)note {
    [self setPlayerBarVisible:YES];
}

- (void)handlePlayerDidStopPlayingNotification:(NSNotification *)note {
    [self setPlayerBarVisible:NO];
}

// The player rises from below the window and floats over the grid, which stays where it is. Only the
// room to scroll the last row clear of the player changes, and nothing moves on screen when it does.
//
// Out of sight the player sits its own full height below the window edge, which is further than the
// gap it keeps whilst showing, so nothing of it is left peeking out.
- (void)setPlayerBarVisible:(BOOL)playerBarVisible {
    // Picking a held stream up again opens it afresh, so it reports that it has started playing whilst
    // the bar has been standing there the whole time. Without this it would fly in a second time, from
    // under a window edge it never went back to.
    if (_playerBarVisible == playerBarVisible) {
        return;
    }

    _playerBarVisible = playerBarVisible;

    let newConstant = (playerBarVisible ? -kOuterEdgeMargin : kLWPlayerViewHeight);

    // The player's own height, the gap below it, and the same gap again above it, so the last row of
    // podcasts can be scrolled as clear of the player as the player is of the window.
    self.playerInset = (playerBarVisible ? kLWPlayerViewHeight + (2 * kOuterEdgeMargin) : 0.0);
    [self.view setNeedsLayout:YES];

    let playerView = self.playerViewController.view;
    let travel = kLWPlayerViewHeight + kOuterEdgeMargin;

    if (!playerBarVisible) {
        @weakify(self);
        [NSAnimationContext runAnimationGroup:^(NSAnimationContext *context) {
            context.duration = kLWDepartureDuration;
            context.timingFunction = LWDepartureCurve();

            @strongify(self);
            self.playerViewBottomConstraint.animator.constant = newConstant;

        } completionHandler:nil];

        return;
    }

    // The constraint is moved without animating and the travel is done by the layer instead, which is
    // what leaves the spring somewhere it can overshoot.
    self.playerViewBottomConstraint.constant = newConstant;
    [self.view layoutSubtreeIfNeeded];

    // Core Animation animates keyframes and knows no curve of this shape, so the curve is handed to it
    // as a list of where the player stands at even moments along the way.
    let rise = [CAKeyframeAnimation animationWithKeyPath:@"transform.translation.y"];
    let positions = [NSMutableArray arrayWithCapacity:kPlayerArrivalSampleCount];
    for (NSNumber *remainder in LWArrivalRemainderSamples(kPlayerArrivalSampleCount)) {
        [positions addObject:@(-travel * remainder.doubleValue)];
    }

    rise.values = positions;
    rise.duration = kLWArrivalDuration;
    rise.calculationMode = kCAAnimationLinear;

    playerView.wantsLayer = YES;
    [playerView.layer addAnimation:rise forKey:@"LWPlayerArrival"];
}

// MARK: - Playback Key

// Space toggles playback. It is watched for here rather than given to a menu item, because a menu
// key equivalent without a modifier is claimed before the first responder ever sees the key, and the
// search field would stop accepting a space at all.
- (void)setupPlaybackKey {
    @weakify(self);
    self.playbackKeyMonitor = [NSEvent addLocalMonitorForEventsMatchingMask:NSEventMaskKeyDown handler:^NSEvent *(NSEvent *event) {
        @strongify(self);
        if (![self shouldTogglePlaybackForKeyEvent:event]) {
            return event;
        }

        [LWPlayer.sharedInstance togglePlayback];
        return nil;
    }];
}

- (BOOL)shouldTogglePlaybackForKeyEvent:(NSEvent *)event {
    if (event.window != self.view.window) {
        return NO;
    }

    let modifiers = (event.modifierFlags & NSEventModifierFlagDeviceIndependentFlagsMask);
    if (modifiers != 0 || ![event.charactersIgnoringModifiers isEqualToString:@" "]) {
        return NO;
    }

    // Whilst somebody is typing, a space is a space. The field editor is an NSText, which is what the
    // search field puts in the responder chain whilst it has focus.
    if ([self.view.window.firstResponder isKindOfClass:NSText.class]) {
        return NO;
    }

    // Nothing loaded means nothing to toggle, and the key belongs to whoever else wants it.
    return (LWPlayer.sharedInstance.status != LWPlayerStatusUndefined);
}

// MARK: - Search

// Sent by the Find item in the Edit menu, so Command-F reaches the field whatever holds focus.
- (void)focusSearchField:(id)sender {
    [self.searchControl beginSearchInteraction];
}

// Empties the field, puts the grid back and shuts the pill. The term has to be cleared here, because
// emptying the field in code is not an edit and never reaches -controlTextDidChange:.
- (void)dismissSearchField {
    self.searchControl.textField.stringValue = @"";
    LWChannelManager.sharedManager.searchTerm = nil;

    [self.view.window makeFirstResponder:nil];
    [self.searchControl setOpen:NO animated:YES];
}

// Escape reaches the controller through the responder chain and closes an expanded channel. Whilst the
// caret sits in the search field the field editor answers it first, which is the delegate method below.
- (void)cancelOperation:(id)sender {
    [self.gridViewController collapseOpenDetailView];
}

// MARK: - NSTextFieldDelegate

- (void)controlTextDidChange:(NSNotification *)note {
    LWChannelManager.sharedManager.searchTerm = self.searchControl.textField.stringValue;
}

// The field is left open whilst something is in it, however focus was lost. Shutting it there would
// take a filtered grid and remove the one thing on screen that says why it is filtered.
- (void)controlTextDidEndEditing:(NSNotification *)note {
    if (self.searchControl.textField.stringValue.length == 0) {
        [self.searchControl setOpen:NO animated:YES];
    }
}

// Escape empties the field on its own, and the field editor keeps it for itself rather than passing it
// on, so the rest of what Escape means for the search happens here.
- (BOOL)control:(NSControl *)control textView:(NSTextView *)textView doCommandBySelector:(SEL)commandSelector {
    if (commandSelector == @selector(cancelOperation:)) {
        [self dismissSearchField];
        return YES;
    }

    return NO;
}

// MARK: - Actions

- (void)applyChannelFilterCriteria:(LWChannelFilterCriteria)filterCriteria {
    let channelManager = LWChannelManager.sharedManager;
    if (channelManager.channelFilterCriteria != filterCriteria) {
        channelManager.channelFilterCriteria = filterCriteria;
    }
}

- (void)showLoginSignupSheet {
    let loginViewController = LWAuthViewController.viewController;
    loginViewController.authType = LWAuthenticationTypeLogin;

    let navigationController = [[LWNavigationController alloc] initWithRootViewController:loginViewController];
    [self presentViewControllerAsSheet:navigationController];
}

- (void)showUserInfoPopover:(NSButton *)sender {
    self.userInfoViewController = LWUserInfoViewController.viewController;
    self.userInfoViewController.delegate = self;

    self.userInfoPopover = NSPopover.new;
    self.userInfoPopover.contentViewController = self.userInfoViewController;
    self.userInfoPopover.delegate = self;
    self.userInfoPopover.behavior = NSPopoverBehaviorSemitransient;
    [self.userInfoPopover showRelativeToRect:NSZeroRect ofView:sender preferredEdge:NSRectEdgeMaxY];
}

- (void)closeUserInfoPopover {
    [self.userInfoPopover close];
    self.userInfoPopover = nil;
}

// MARK: - NSToolbarDelegate

- (NSArray<NSString *> *)toolbarDefaultItemIdentifiers:(NSToolbar *)toolbar {
    return self.defaultToolbarItemIdentifiers;
}

- (NSArray<NSString *> *)toolbarAllowedItemIdentifiers:(NSToolbar *)toolbar {
    return self.defaultToolbarItemIdentifiers;
}

- (NSArray<NSString *> *)toolbarSelectableItemIdentifiers:(NSToolbar *)toolbar {
    return self.selectableToolbarItemIdentifiers;
}

- (NSToolbarItem *)toolbar:(NSToolbar *)toolbar itemForItemIdentifier:(NSString *)itemIdentifier willBeInsertedIntoToolbar:(BOOL)flag {
    let toolbarItem = [[NSToolbarItem alloc] initWithItemIdentifier:itemIdentifier];

    if ([itemIdentifier isEqualToString:kLWChannelFilterIdentifier]) {
        toolbarItem.view = self.channelFilterControl;
    }
    else if ([itemIdentifier isEqualToString:kLWToolbarSearchFieldIdentifier]) {
        toolbarItem.view = self.searchControl;
    }
    else if ([itemIdentifier isEqualToString:kLWToolbarLoginButtonIdentifier]) {
        toolbarItem.view = self.authenticateButton;
    }

    return toolbarItem;
}

// MARK: - NSPopoverDelegate

- (void)popoverDidClose:(NSNotification *)note {
    [self closeUserInfoPopover];
}

// MARK: - LWUserInfoViewDelegate

- (void)userInfoViewControllerWantsLogoutAction {
    @weakify(self);
    [LWUserManager.sharedManager logOutInBackgroundWithCompletion:^(NSError *error) {
        dispatch_async(dispatch_get_main_queue(), ^{
            @strongify(self);
            [self closeUserInfoPopover];
        });
    }];
}

- (void)userInfoViewControllerWantsUserDeleteAction {
    NSInteger result = [self presentConfirmationWithTitle:NSLocalizedString(@"Delete Account", @"Alert Title")
                                              messageText:NSLocalizedString(@"Do you really want to delete your account?", @"Alert Message")
                                          informativeText:nil
                                        actionButtonTitle:NSString.remove];

    @weakify(self);

    switch (result) {
        // Cancel
        case NSAlertFirstButtonReturn: {
            dispatch_async(dispatch_get_main_queue(), ^{
                @strongify(self);
                [self closeUserInfoPopover];
            });
            break;
        }

        // Delete Account
        case NSAlertSecondButtonReturn: {
            dispatch_async(dispatch_get_main_queue(), ^{
                @strongify(self);
                [LWUserManager.sharedManager deleteAccountWithCompletion:^(Boolean deleteExecuted) {
                    @strongify(self);
                    [self closeUserInfoPopover];
                }];
            });
            break;
        }
    }
}

- (BOOL)validateMenuItem:(NSMenuItem *)menuItem {
    if ([menuItem isEqual:NSApp.subscribedPodcastsMenuItem]) {
        return PFUser.currentUser.hasSubscribedChannels;
    }

    return YES;
}

// MARK: - Public API

- (void)showAvailablePodcasts {
    if (LWChannelManager.sharedManager.channelFilterCriteria == LWChannelFilterCriteriaAvailable) {
        return;
    }
    [self showChannelFilterCriteriaAsSelected:LWChannelFilterCriteriaAvailable];
    LWChannelManager.sharedManager.channelFilterCriteria = LWChannelFilterCriteriaAvailable;
}

- (void)showSubscribedPodcasts {
    if (PFUser.currentUser.hasSubscribedChannels) {
        if (LWChannelManager.sharedManager.channelFilterCriteria == LWChannelFilterCriteriaSubscribed) {
            return;
        }
        [self showChannelFilterCriteriaAsSelected:LWChannelFilterCriteriaSubscribed];
        LWChannelManager.sharedManager.channelFilterCriteria = LWChannelFilterCriteriaSubscribed;
    }
}

@end
