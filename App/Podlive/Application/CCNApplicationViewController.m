//
//  Created by Frank Gregor on 30/04/16.
//  Copyright © 2016 cocoa:naut. All rights reserved.
//

#import "CCNApplicationDelegate.h"
#import "CCNApplicationViewController.h"
#import "CCNChannelGridViewController.h"
#import "CCNPlayerViewController.h"
#import "CCNUserInfoViewController.h"
#import "CCNAuthViewController.h"
#import "CCNLoginLogoutButton.h"

#import "CCNPreferencesWindowController.h"
#import "CCNPreferencesGeneral.h"
#import "CCNPreferencesAudio.h"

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


typedef void(^CCNLoginLogoutButtonAction)(__kindof NSButton *actionButton);

// Everything in the title bar stands this tall: the two filter pills, the search button and the
// avatar. The pill is the reference and the other two take their size from it, so the bar reads as one
// row of controls rather than as three things that happen to sit beside each other.
static const CGFloat kToolbarItemHeight = 34.0;

// How finely the player's arrival is handed to Core Animation. At this many the step between two
// samples is under a tenth of a point, which is less than a screen can draw.
static const NSUInteger kPlayerArrivalSampleCount = 240;

#pragma mark - CCNChannelFilterControl

// AppKit has no control that draws a pill behind a symbol with its label centred underneath: a
// segmented control has no labels below, and a toolbar item group places its labels against the group
// rather than under each symbol, which leaves them visibly off to one side. So this draws it.
static const CGFloat kFilterSymbolPointSize = 24.0;
static const CGFloat kFilterPillWidth       = 66.0;
static const CGFloat kFilterSegmentSpacing  = 6.0;

@interface CCNChannelFilterSegment : NSObject
@property (nonatomic, assign) CCNChannelFilterCriteria criteria;
@property (nonatomic, copy) NSString *symbolName;
@property (nonatomic, copy) NSString *label;
@property (nonatomic, assign) BOOL enabled;
@end

@implementation CCNChannelFilterSegment
@end


@interface CCNChannelFilterControl : NSView
@property (nonatomic, copy) NSArray<CCNChannelFilterSegment *> *segments;
@property (nonatomic, assign) CCNChannelFilterCriteria selectedCriteria;
@property (nonatomic, copy) void (^selectionHandler)(CCNChannelFilterCriteria criteria);
@end

@implementation CCNChannelFilterControl

- (instancetype)initWithSegments:(NSArray<CCNChannelFilterSegment *> *)segments {
    self = [super initWithFrame:NSZeroRect];
    if (!self) return nil;

    _segments = [segments copy];
    _selectedCriteria = CCNChannelFilterCriteriaAvailable;

    return self;
}

// Without this the control has no size of its own: a toolbar lays its item out by constraints, and a
// view that states no size collapses to nothing and draws nothing.
- (NSSize)intrinsicContentSize {
    let width = (self.segments.count * kFilterPillWidth) + ((self.segments.count - 1) * kFilterSegmentSpacing);

    return NSMakeSize(width, kToolbarItemHeight);
}

- (void)setSelectedCriteria:(CCNChannelFilterCriteria)selectedCriteria {
    if (_selectedCriteria == selectedCriteria) {
        return;
    }

    _selectedCriteria = selectedCriteria;
    [self setNeedsDisplay:YES];
}

// Every segment is the same width, so the two sit evenly whatever their labels say.
- (NSRect)pillRectForSegmentAtIndex:(NSInteger)index {
    let originX = index * (kFilterPillWidth + kFilterSegmentSpacing);

    return NSMakeRect(originX, NSMidY(self.bounds) - kToolbarItemHeight / 2, kFilterPillWidth, kToolbarItemHeight);
}

- (void)updateTrackingAreas {
    [super updateTrackingAreas];
    [self removeAllToolTips];

    for (NSInteger index = 0; index < self.segments.count; index++) {
        [self addToolTipRect:[self pillRectForSegmentAtIndex:index]
                       owner:self.segments[index].label
                    userData:NULL];
    }
}

- (void)mouseUp:(NSEvent *)event {
    let point = [self convertPoint:event.locationInWindow fromView:nil];

    for (NSInteger index = 0; index < self.segments.count; index++) {
        let segment = self.segments[index];
        let segmentRect = NSMakeRect(index * (kFilterPillWidth + kFilterSegmentSpacing), 0, kFilterPillWidth, NSHeight(self.bounds));

        if (NSPointInRect(point, segmentRect) && segment.enabled) {
            self.selectedCriteria = segment.criteria;
            if (self.selectionHandler) {
                self.selectionHandler(segment.criteria);
            }
            return;
        }
    }
}

- (void)drawRect:(NSRect)dirtyRect {
    for (NSInteger index = 0; index < self.segments.count; index++) {
        let segment = self.segments[index];
        let pillRect = [self pillRectForSegmentAtIndex:index];
        let isSelected = (segment.criteria == self.selectedCriteria);

        if (isSelected) {
            let pillPath = [NSBezierPath bezierPathWithRoundedRect:pillRect
                                                           xRadius:NSHeight(pillRect) / 2
                                                           yRadius:NSHeight(pillRect) / 2];
            [NSColor.unemphasizedSelectedContentBackgroundColor setFill];
            [pillPath fill];
        }

        let symbolColor = (segment.enabled
                           ? (isSelected ? NSColor.labelColor : NSColor.secondaryLabelColor)
                           : NSColor.tertiaryLabelColor);

        let symbol = [NSImage hierarchicalSymbolNamed:segment.symbolName
                                            pointSize:kFilterSymbolPointSize
                                                color:symbolColor
                                          description:segment.label];
        let symbolRect = NSMakeRect(NSMidX(pillRect) - symbol.size.width / 2,
                                    NSMidY(pillRect) - symbol.size.height / 2,
                                    symbol.size.width,
                                    symbol.size.height);
        [symbol drawInRect:symbolRect];

    }
}

@end


#pragma mark - CCNToolbarSearchControl

// Open, the control is wide enough for a podcast name and still leaves the filter in the middle of the
// title bar. Shut, it is as wide as it is tall, which is what makes it a round button.
static const CGFloat kToolbarSearchOpenWidth    = 200.0;
static const CGFloat kSearchSymbolPointSize     = 18.0;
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
@interface CCNToolbarSearchControl : NSButton

@property (nonatomic, readonly, getter=isOpen) BOOL open;

/** Where what is typed goes. It is hidden whilst the control is shut. */
@property (nonatomic, readonly) NSTextField *textField;

/** Opens the control and puts the caret in the field. */
- (void)beginSearchInteraction;

/** Shuts it again, or opens it without the caret following. */
- (void)setOpen:(BOOL)open animated:(BOOL)animated;

@end


@interface CCNToolbarSearchControl ()
@property (nonatomic, strong) NSLayoutConstraint *widthConstraint;
@property (nonatomic, strong) NSImage *symbol;
@property (nonatomic, assign) NSRect symbolInk;

// Whilst it is opening, the width is stepped once per frame rather than handed to an animator.
@property (nonatomic, strong) CADisplayLink *openingLink;
@property (nonatomic, assign) CFTimeInterval openingBegan;
@property (nonatomic, assign) CGFloat openingFromWidth;
@property (nonatomic, copy) void (^openingCompletion)(void);
@end

@implementation CCNToolbarSearchControl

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

    self.widthConstraint = [self.widthAnchor constraintEqualToConstant:kToolbarItemHeight];
    [NSLayoutConstraint activateConstraints:@[
        self.widthConstraint,
        [self.heightAnchor constraintEqualToConstant:kToolbarItemHeight]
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
    [self setNeedsDisplay:YES];

    // Shutting whilst it is still opening drops what was to happen once it had opened, which is the
    // caret going into a field that is on its way off screen again.
    [self endOpening];

    if (!open) {
        self.textField.hidden = YES;
    }

    let targetWidth = (open ? kToolbarSearchOpenWidth : kToolbarItemHeight);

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
        context.duration = kCCNDepartureDuration;
        context.timingFunction = CCNDepartureCurve();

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
    let settled = (elapsed >= kCCNArrivalDuration);
    let remainder = (settled ? 0.0 : CCNArrivalRemainder(elapsed));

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
    self.symbol = [NSImage hierarchicalSymbolNamed:kSearchSymbolName
                                         pointSize:kSearchSymbolPointSize
                                             color:NSColor.labelColor
                                       description:NSLocalizedString(@"Search podcasts", @"Search Field Placeholder")];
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
    let travel = kToolbarSearchOpenWidth - kToolbarItemHeight;
    let progress = MIN(MAX((travel > 0.0 ? (NSWidth(self.bounds) - kToolbarItemHeight) / travel : 0.0), 0.0), 1.0);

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

    let lineHeight = ceil(self.textField.font.ascender - self.textField.font.descender + self.textField.font.leading);
    let originX = self.symbolInkMaxX + kSearchTextGap;
    let maxX = NSMaxX(self.bounds) - kSearchSymbolLeftInset;

    self.textField.frame = NSMakeRect(originX,
                                      NSMidY(self.bounds) - lineHeight / 2,
                                      MAX(0.0, maxX - originX),
                                      lineHeight);
}

// The same pill the filter draws, at the same height, so the two read as one row of controls.
- (void)drawRect:(NSRect)dirtyRect {
    let pillPath = [NSBezierPath bezierPathWithRoundedRect:self.bounds
                                                   xRadius:NSHeight(self.bounds) / 2
                                                   yRadius:NSHeight(self.bounds) / 2];
    [NSColor.unemphasizedSelectedContentBackgroundColor setFill];
    [pillPath fill];

    [self.symbol drawInRect:self.symbolRect];
}

@end


@interface CCNApplicationViewController () <NSPopoverDelegate, NSToolbarDelegate, NSMenuItemValidation, NSTextFieldDelegate, CCNUserInfoViewDelegate>
@property (nonatomic, strong) CCNPlayerViewController *playerViewController;
@property (nonatomic, strong) NSLayoutConstraint *playerViewBottomConstraint;
@property (nonatomic, strong) CCNChannelGridViewController *gridViewController;

@property (nonatomic, readonly) NSArray<NSString *> *defaultToolbarItemIdentifiers;
@property (nonatomic, readonly) NSArray<NSString *> *selectableToolbarItemIdentifiers;
@property (nonatomic, readonly) CCNPreferencesWindowController *preferences;

@property (nonatomic, readonly) CCNLoginLogoutButton *authenticateButton;
@property (nonatomic, readonly) CCNLoginLogoutButtonAction authenticateButtonLoggedOutStateAction;
@property (nonatomic, readonly) CCNLoginLogoutButtonAction authenticateButtonLoggedInStateAction;
@property (nonatomic, strong) CCNChannelFilterControl *channelFilterControl;
@property (nonatomic, strong) CCNToolbarSearchControl *searchControl;

@property (nonatomic, strong) NSPopover *userInfoPopover;
@property (nonatomic, strong) CCNUserInfoViewController *userInfoViewController;

@property (nonatomic, strong) NSVisualEffectView *frostedHeader;
@property (nonatomic, strong) NSLayoutConstraint *frostedHeaderBottomConstraint;
@property (nonatomic, assign) CGFloat playerInset;

@property (nullable, nonatomic, strong) id playbackKeyMonitor;
@end

@implementation CCNApplicationViewController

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
}

- (void)viewWillAppear {
    [super viewWillAppear];

    let currentUserHasSubscribedChannels = PFUser.currentUser.hasSubscribedChannels;
    [self setChannelFilterCriteria:CCNChannelFilterCriteriaSubscribed enabled:currentUserHasSubscribedChannels];
}

// -populateMainWindow in CCNApplicationDelegate can put this controller into a freshly built window,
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
    [self showChannelFilterCriteriaAsSelected:CCNChannelManager.sharedManager.channelFilterCriteria];
}

// The header is as tall as the title bar because it is pinned to the guide that marks it, and the grid
// takes that height from the header rather than from the window. Asking the window means asking when
// it has settled, and it settles late: it reports zero, then 32, then 52. A header pinned to the guide
// resizes when the guide does, and that resize is what brings us back here.
- (void)viewDidLayout {
    [super viewDidLayout];

    [self.gridViewController setTopInset:NSHeight(self.frostedHeader.frame) bottomInset:self.playerInset];
}

- (void)dealloc {
    // -populateMainWindow in CCNApplicationDelegate builds a fresh controller whenever the main
    // window is gone, so the registrations of the previous one must go with it.
    [NSNotificationCenter.defaultCenter removeObserver:self];

    if (self.playbackKeyMonitor) {
        [NSEvent removeMonitor:self.playbackKeyMonitor];
    }
}

// MARK: - Setup

- (void)setupUI {
    self.gridViewController = CCNChannelGridViewController.viewController;
    [self.view addSubview:self.gridViewController.view];

    // Sits where the title bar is and frosts the podcasts passing behind it, exactly as the player
    // does. It goes in above the grid and below everything else.
    self.frostedHeader = NSView.frostedBackgroundView;
    [self.view addSubview:self.frostedHeader];

    self.playerViewController = CCNPlayerViewController.viewController;
    [self addChildViewController:self.playerViewController];
    [self.view addSubview:self.playerViewController.view];
}

- (void)setupNotifications {
    let nc = NSNotificationCenter.defaultCenter;
    [nc addObserver:self selector:@selector(handleLogInSignupNotification:)                 name:CCNSignUpSuccessNotification               object:nil];
    [nc addObserver:self selector:@selector(handleLogInSignupNotification:)                 name:CCNLogInSuccessNotification                object:nil];
    [nc addObserver:self selector:@selector(handleLogOutNotification:)                      name:CCNLogOutNotification                      object:nil];
    [nc addObserver:self selector:@selector(handleChannelSubscriptionUpdatedNotification:)  name:CCNChannelSubscriptionUpdatedNotification  object:nil];
    [nc addObserver:self selector:@selector(handlePlayerDidStartPlayingNotification:)       name:CCNPlayerDidStartPlayingNotification       object:nil];
    [nc addObserver:self selector:@selector(handlePlayerDidStopPlayingNotification:)        name:CCNPlayerDidStopPlayingNotification        object:nil];
}

// MARK: - Auto Layout

- (void)setupConstraints {
    if (!self.playerViewBottomConstraint) {
        self.playerViewBottomConstraint = [self.playerViewController.view.bottomAnchor constraintEqualToAnchor:self.playerViewController.view.superview.bottomAnchor];
        self.playerViewBottomConstraint.constant = kCCNPlayerViewHeight;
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
        
        // The player floats clear of the window on three sides rather than sitting flush against it.
        [self.playerViewController.view.leftAnchor constraintEqualToAnchor:self.playerViewController.view.superview.leftAnchor constant:kOuterEdgeMargin],
        [self.playerViewController.view.rightAnchor constraintEqualToAnchor:self.playerViewController.view.superview.rightAnchor constant:-kOuterEdgeMargin],
        [self.playerViewController.view.heightAnchor constraintEqualToConstant:kCCNPlayerViewHeight],

        self.playerViewBottomConstraint
    ]];
}

// MARK: - Custom Accessors

- (CCNChannelFilterControl *)channelFilterControl {
    if (_channelFilterControl) {
        return _channelFilterControl;
    }

    let all = CCNChannelFilterSegment.new;
    all.criteria = CCNChannelFilterCriteriaAvailable;
    all.label = NSLocalizedString(@"All", @"Toolbar label, every podcast");
    all.enabled = YES;
    all.symbolName = @"square.grid.3x3.topleft.filled";

    let subscribed = CCNChannelFilterSegment.new;
    subscribed.criteria = CCNChannelFilterCriteriaSubscribed;
    subscribed.label = NSLocalizedString(@"Subscribed", @"Toolbar label, the podcasts this account follows");
    subscribed.enabled = PFUser.currentUser.hasSubscribedChannels;
    subscribed.symbolName = @"star.square.on.square";

    @weakify(self);
    _channelFilterControl = [[CCNChannelFilterControl alloc] initWithSegments:@[ all, subscribed ]];
    _channelFilterControl.selectedCriteria = CCNChannelManager.sharedManager.channelFilterCriteria;
    _channelFilterControl.selectionHandler = ^(CCNChannelFilterCriteria criteria) {
        @strongify(self);
        [self applyChannelFilterCriteria:criteria];
    };

    return _channelFilterControl;
}

- (void)setChannelFilterCriteria:(CCNChannelFilterCriteria)criteria enabled:(BOOL)enabled {
    for (CCNChannelFilterSegment *theSegment in self.channelFilterControl.segments) {
        if (theSegment.criteria == criteria) {
            theSegment.enabled = enabled;
        }
    }

    [self.channelFilterControl setNeedsDisplay:YES];
}

- (void)showChannelFilterCriteriaAsSelected:(CCNChannelFilterCriteria)criteria {
    self.channelFilterControl.selectedCriteria = criteria;
}

- (CCNToolbarSearchControl *)searchControl {
    if (_searchControl) {
        return _searchControl;
    }

    _searchControl = CCNToolbarSearchControl.new;
    _searchControl.textField.delegate = self;

    return _searchControl;
}

- (NSArray<NSString *> *)defaultToolbarItemIdentifiers {
    return @[
        NSToolbarFlexibleSpaceItemIdentifier,
        kCCNChannelFilterIdentifier,
        NSToolbarFlexibleSpaceItemIdentifier,
        kCCNToolbarSearchFieldIdentifier,
        kCCNToolbarLoginButtonIdentifier,
    ];
}

- (NSArray<NSString *> *)selectableToolbarItemIdentifiers {
    return @[
        kCCNChannelFilterIdentifier,
    ];
}

- (CCNPreferencesWindowController *)preferences {
    static dispatch_once_t _onceToken;
    static CCNPreferencesWindowController *_preferences = nil;

    // CCNPreferencesSync is left out because nothing is behind its buttons yet, and a pane that does
    // nothing is worse than one that is not offered.
    dispatch_once(&_onceToken, ^{
        _preferences = CCNPreferencesWindowController.new;

        [_preferences setPreferencesViewControllers:@[
            CCNPreferencesGeneral.new,
            CCNPreferencesAudio.new
        ]];
    });
    return _preferences;
}

- (CCNLoginLogoutButton *)authenticateButton {
    static dispatch_once_t _onceToken;
    static CCNLoginLogoutButton *_button = nil;

    dispatch_once(&_onceToken, ^{
        let user = PFUser.currentUser;
        let avatarImage = self.loggedOutToolbarAvatar;

        _button = [CCNLoginLogoutButton
                   buttonWithImage:avatarImage
                   actionHandler:(CCNUserManager.sharedManager.userIsAuthenticated ? self.authenticateButtonLoggedInStateAction : self.authenticateButtonLoggedOutStateAction)
        ];
        _button.frame = NSMakeRect(0, 0, avatarImage.size.width, avatarImage.size.height);

        if (user.email) {
            _button.loggedIn = user.isAuthenticated;

            // The avatar is shown as it is either way. The ring around it is what says whether anybody
            // is signed in, and tinting a photograph does not mute it: -imageTintedWithColor: fills
            // everything the alpha covers, which for a photograph is all of it.
            [CCNUserManager.sharedManager avatarImageForUser:user withPlaceholderImage:avatarImage completion:^(NSImage *fetchedImage) {
                _button.image = fetchedImage;
            }];
        }
    });
    return _button;
}

// The toolbar avatar is built at first draw, on login and on logout, and all three need the same
// size. Two of them also need the muted tint that says nobody is signed in.
- (NSImage *)toolbarAvatarPlaceholder {
    return [NSImage anonymousAvatarWithSize:NSMakeSize(kToolbarItemHeight, kToolbarItemHeight)];
}

- (NSImage *)loggedOutToolbarAvatar {
    return [self.toolbarAvatarPlaceholder imageTintedWithColor:NSColor.userLoggedOutStatusColor];
}

- (CCNLoginLogoutButtonAction)authenticateButtonLoggedOutStateAction {
    @weakify(self);
    return ^(NSButton *actionButton) {
        @strongify(self);
        [self showLoginSignupSheet];
    };
}

- (CCNLoginLogoutButtonAction)authenticateButtonLoggedInStateAction {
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
    self.authenticateButton.loggedIn = YES;
    self.authenticateButton.actionHandler = self.authenticateButtonLoggedInStateAction;

    [self resetSegmentedControlToAvailable];

    @weakify(self);
    [CCNUserManager.sharedManager avatarImageForUser:user withPlaceholderImage:self.toolbarAvatarPlaceholder completion:^(NSImage *fetchedImage) {
        @strongify(self);
        self.authenticateButton.image = fetchedImage;
    }];
}

- (void)handleLogOutNotification:(NSNotification *)note {
    self.authenticateButton.loggedIn = NO;
    self.authenticateButton.actionHandler = self.authenticateButtonLoggedOutStateAction;
    self.authenticateButton.image = self.loggedOutToolbarAvatar;

    [self resetSegmentedControlToAvailable];
}

// Signing in and signing out both put the grid back to every available podcast, because the
// subscribed segment belongs to whoever was signed in a moment ago.
- (void)resetSegmentedControlToAvailable {
    [self showChannelFilterCriteriaAsSelected:CCNChannelFilterCriteriaAvailable];
    [self setChannelFilterCriteria:CCNChannelFilterCriteriaSubscribed enabled:PFUser.currentUser.hasSubscribedChannels];
    [self applyChannelFilterCriteria:CCNChannelFilterCriteriaAvailable];
}

- (void)handleChannelSubscriptionUpdatedNotification:(NSNotification *)note {
    let hasSubscribedChannels = PFUser.currentUser.hasSubscribedChannels;

    [self setChannelFilterCriteria:CCNChannelFilterCriteriaSubscribed enabled:hasSubscribedChannels];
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
    let newConstant = (playerBarVisible ? -kOuterEdgeMargin : kCCNPlayerViewHeight);

    // The player's own height, the gap below it, and the same gap again above it, so the last row of
    // podcasts can be scrolled as clear of the player as the player is of the window.
    self.playerInset = (playerBarVisible ? kCCNPlayerViewHeight + (2 * kOuterEdgeMargin) : 0.0);
    [self.view setNeedsLayout:YES];

    let playerView = self.playerViewController.view;
    let travel = kCCNPlayerViewHeight + kOuterEdgeMargin;

    if (!playerBarVisible) {
        @weakify(self);
        [NSAnimationContext runAnimationGroup:^(NSAnimationContext *context) {
            context.duration = kCCNDepartureDuration;
            context.timingFunction = CCNDepartureCurve();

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
    for (NSNumber *remainder in CCNArrivalRemainderSamples(kPlayerArrivalSampleCount)) {
        [positions addObject:@(-travel * remainder.doubleValue)];
    }

    rise.values = positions;
    rise.duration = kCCNArrivalDuration;
    rise.calculationMode = kCAAnimationLinear;

    playerView.wantsLayer = YES;
    [playerView.layer addAnimation:rise forKey:@"CCNPlayerArrival"];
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

        [CCNPlayer.sharedInstance togglePlayback];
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
    return (CCNPlayer.sharedInstance.status != CCNPlayerStatusUndefined);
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
    CCNChannelManager.sharedManager.searchTerm = nil;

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
    CCNChannelManager.sharedManager.searchTerm = self.searchControl.textField.stringValue;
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

- (void)applyChannelFilterCriteria:(CCNChannelFilterCriteria)filterCriteria {
    let channelManager = CCNChannelManager.sharedManager;
    if (channelManager.channelFilterCriteria != filterCriteria) {
        channelManager.channelFilterCriteria = filterCriteria;
    }
}

- (void)showLoginSignupSheet {
    let loginViewController = CCNAuthViewController.viewController;
    loginViewController.authType = CCNAuthenticationTypeLogin;

    let navigationController = [[CCNNavigationController alloc] initWithRootViewController:loginViewController];
    [self presentViewControllerAsSheet:navigationController];
}

- (void)showUserInfoPopover:(NSButton *)sender {
    self.userInfoViewController = CCNUserInfoViewController.viewController;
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

    if ([itemIdentifier isEqualToString:kCCNChannelFilterIdentifier]) {
        toolbarItem.view = self.channelFilterControl;
    }
    else if ([itemIdentifier isEqualToString:kCCNToolbarSearchFieldIdentifier]) {
        toolbarItem.view = self.searchControl;
    }
    else if ([itemIdentifier isEqualToString:kCCNToolbarLoginButtonIdentifier]) {
        toolbarItem.view = self.authenticateButton;
    }

    return toolbarItem;
}

// MARK: - NSPopoverDelegate

- (void)popoverDidClose:(NSNotification *)note {
    [self closeUserInfoPopover];
}

// MARK: - CCNUserInfoViewDelegate

- (void)userInfoViewControllerWantsLogoutAction {
    @weakify(self);
    [CCNUserManager.sharedManager logOutInBackgroundWithCompletion:^(NSError *error) {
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
                [CCNUserManager.sharedManager deleteAccountWithCompletion:^(Boolean deleteExecuted) {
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

- (void)showPreferences {
    [self.preferences showPreferencesWindow];
}

- (void)showAvailablePodcasts {
    if (CCNChannelManager.sharedManager.channelFilterCriteria == CCNChannelFilterCriteriaAvailable) {
        return;
    }
    [self showChannelFilterCriteriaAsSelected:CCNChannelFilterCriteriaAvailable];
    CCNChannelManager.sharedManager.channelFilterCriteria = CCNChannelFilterCriteriaAvailable;
}

- (void)showSubscribedPodcasts {
    if (PFUser.currentUser.hasSubscribedChannels) {
        if (CCNChannelManager.sharedManager.channelFilterCriteria == CCNChannelFilterCriteriaSubscribed) {
            return;
        }
        [self showChannelFilterCriteriaAsSelected:CCNChannelFilterCriteriaSubscribed];
        CCNChannelManager.sharedManager.channelFilterCriteria = CCNChannelFilterCriteriaSubscribed;
    }
}

@end
