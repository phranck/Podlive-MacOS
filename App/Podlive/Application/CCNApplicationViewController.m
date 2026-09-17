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
#import "CCNSearchViewController.h"
#import "CCNSearchViewController_Private.h"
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

// The toolbar avatar is a fixed size because it sits in a toolbar item that never resizes.
static const CGFloat kToolbarAvatarEdgeLength = 30.0;

#pragma mark - CCNChannelFilterControl

// AppKit has no control that draws a pill behind a symbol with its label centred underneath: a
// segmented control has no labels below, and a toolbar item group places its labels against the group
// rather than under each symbol, which leaves them visibly off to one side. So this draws it.
// The title bar is 32 points tall, so the pill, the gap and the label together have to fit inside that
// or the label is cut off at the bottom.
static const CGFloat kFilterControlHeight   = 32.0;
static const CGFloat kFilterSymbolPointSize = 13.0;
static const CGFloat kFilterPillWidth       = 52.0;
static const CGFloat kFilterPillHeight      = 19.0;
static const CGFloat kFilterLabelSpacing    = 0.0;
static const CGFloat kFilterSegmentSpacing  = 6.0;

@interface CCNChannelFilterSegment : NSObject
@property (nonatomic, assign) CCNChannelFilterCriteria criteria;
@property (nonatomic, strong) NSImage *symbol;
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
    let width = (segments.count * kFilterPillWidth) + ((segments.count - 1) * kFilterSegmentSpacing);

    self = [super initWithFrame:NSMakeRect(0, 0, width, kFilterControlHeight)];
    if (!self) return nil;

    _segments = [segments copy];
    _selectedCriteria = CCNChannelFilterCriteriaAvailable;

    return self;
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
    let labelHeight = ceil([NSFont systemFontOfSize:NSFont.smallSystemFontSize].boundingRectForFont.size.height);
    let contentHeight = kFilterPillHeight + kFilterLabelSpacing + labelHeight;
    let contentTop = NSMidY(self.bounds) + contentHeight / 2;

    let originX = index * (kFilterPillWidth + kFilterSegmentSpacing);

    return NSMakeRect(originX, contentTop - kFilterPillHeight, kFilterPillWidth, kFilterPillHeight);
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
    let labelFont = [NSFont systemFontOfSize:NSFont.smallSystemFontSize];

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

        let symbol = [segment.symbol imageWithSymbolConfiguration:
                      [NSImageSymbolConfiguration configurationWithHierarchicalColor:symbolColor]];
        let symbolRect = NSMakeRect(NSMidX(pillRect) - symbol.size.width / 2,
                                    NSMidY(pillRect) - symbol.size.height / 2,
                                    symbol.size.width,
                                    symbol.size.height);
        [symbol drawInRect:symbolRect];

        let attributes = @{
            NSFontAttributeName: labelFont,
            NSForegroundColorAttributeName: symbolColor
        };
        let labelSize = [segment.label sizeWithAttributes:attributes];
        let labelRect = NSMakeRect(NSMidX(pillRect) - labelSize.width / 2,
                                   NSMinY(pillRect) - kFilterLabelSpacing - labelSize.height,
                                   labelSize.width,
                                   labelSize.height);
        [segment.label drawInRect:labelRect withAttributes:attributes];
    }
}

@end


@interface CCNApplicationViewController () <NSPopoverDelegate, NSMenuItemValidation, CCNUserInfoViewDelegate, CCNSearchViewControllerDelegate>
@property (nonatomic, strong) CCNPlayerViewController *playerViewController;
@property (nonatomic, strong) NSLayoutConstraint *playerViewBottomConstraint;
@property (nonatomic, strong) CCNChannelGridViewController *gridViewController;

@property (nonatomic, readonly) CCNPreferencesWindowController *preferences;

@property (nonatomic, readonly) CCNLoginLogoutButton *authenticateButton;
@property (nonatomic, readonly) CCNLoginLogoutButtonAction authenticateButtonLoggedOutStateAction;
@property (nonatomic, readonly) CCNLoginLogoutButtonAction authenticateButtonLoggedInStateAction;
@property (nonatomic, strong) CCNChannelFilterControl *channelFilterControl;
@property (nonatomic, strong) NSTitlebarAccessoryViewController *titlebarViewController;

@property (nonatomic, strong) NSPopover *userInfoPopover;
@property (nonatomic, strong) CCNUserInfoViewController *userInfoViewController;

@property (nonatomic, strong) CCNSearchViewController *searchViewController;
@property (nonatomic, strong) NSLayoutConstraint *searchViewTopConstraint;

@property (nonatomic, strong) NSVisualEffectView *frostedHeader;
@property (nonatomic, strong) NSLayoutConstraint *frostedHeaderBottomConstraint;
@property (nonatomic, assign) CGFloat searchBarInset;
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

    [self attachTitlebarToWindow:window];
}

// The window's title bar is a view of ours rather than a toolbar. A top accessory replaces the title
// bar outright, which is what lets the filter sit in the middle and the avatar at the end, both centred
// on the same line, instead of being placed inside whatever height a toolbar item is granted.
- (void)attachTitlebarToWindow:(NSWindow *)window {
    if (self.titlebarViewController) {
        return;
    }

    let titlebarView = [[NSView alloc] initWithFrame:NSMakeRect(0, 0, NSWidth(window.frame), kCCNTitlebarHeight)];
    titlebarView.autoresizingMask = NSViewWidthSizable;

    [titlebarView addSubview:self.channelFilterControl];
    [titlebarView addSubview:self.authenticateButton];

    self.channelFilterControl.translatesAutoresizingMaskIntoConstraints = NO;
    self.authenticateButton.translatesAutoresizingMaskIntoConstraints = NO;

    [NSLayoutConstraint activateConstraints:@[
        [self.channelFilterControl.centerXAnchor constraintEqualToAnchor:titlebarView.centerXAnchor],
        [self.channelFilterControl.centerYAnchor constraintEqualToAnchor:titlebarView.centerYAnchor],

        [self.authenticateButton.centerYAnchor constraintEqualToAnchor:titlebarView.centerYAnchor],
        [self.authenticateButton.rightAnchor constraintEqualToAnchor:titlebarView.rightAnchor constant:-kOuterEdgeMargin],
        [self.authenticateButton.widthAnchor constraintEqualToConstant:kToolbarAvatarEdgeLength],
        [self.authenticateButton.heightAnchor constraintEqualToAnchor:self.authenticateButton.widthAnchor],
    ]];

    let titlebarViewController = NSTitlebarAccessoryViewController.new;
    titlebarViewController.view = titlebarView;
    titlebarViewController.layoutAttribute = NSLayoutAttributeTop;
    self.titlebarViewController = titlebarViewController;

    [window addTitlebarAccessoryViewController:titlebarViewController];
}

// The header is as tall as the title bar because it is pinned to the guide that marks it, and the grid
// takes that height from the header rather than from the window. Asking the window means asking when
// it has settled, and it settles late: it reports zero, then 32, then 52. A header pinned to the guide
// resizes when the guide does, and that resize is what brings us back here.
- (void)viewDidLayout {
    [super viewDidLayout];

    [self.gridViewController setTopInset:NSHeight(self.frostedHeader.frame) + self.searchBarInset
                             bottomInset:self.playerInset];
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
    // does. It goes in above the grid and below everything else, so the search bar slides over it.
    self.frostedHeader = NSView.frostedBackgroundView;
    [self.view addSubview:self.frostedHeader];

    self.playerViewController = CCNPlayerViewController.viewController;
    [self addChildViewController:self.playerViewController];
    [self.view addSubview:self.playerViewController.view];
    
    self.searchViewController = CCNSearchViewController.viewController;
    self.searchViewController.delegate = self;
    [self addChildViewController:self.searchViewController];
    [self.view addSubview:self.searchViewController.view];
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

    if (!self.searchViewTopConstraint) {
        self.searchViewTopConstraint = [self.searchViewController.view.topAnchor constraintEqualToAnchor:self.searchViewController.view.superview.topAnchor];
        self.searchViewTopConstraint.constant = -kCCNSearchViewHeight;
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
        
        [self.searchViewController.view.leftAnchor constraintEqualToAnchor:self.searchViewController.view.superview.leftAnchor],
        [self.searchViewController.view.rightAnchor constraintEqualToAnchor:self.searchViewController.view.superview.rightAnchor],
        [self.searchViewController.view.heightAnchor constraintEqualToConstant:kCCNSearchViewHeight],

        self.playerViewBottomConstraint,
        self.searchViewTopConstraint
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
    all.symbol = [NSImage hierarchicalSymbolNamed:@"square.grid.3x3.topleft.filled"
                                        pointSize:kFilterSymbolPointSize
                                      description:all.label];

    let subscribed = CCNChannelFilterSegment.new;
    subscribed.criteria = CCNChannelFilterCriteriaSubscribed;
    subscribed.label = NSLocalizedString(@"Subscribed", @"Toolbar label, the podcasts this account follows");
    subscribed.enabled = PFUser.currentUser.hasSubscribedChannels;
    subscribed.symbol = [NSImage hierarchicalSymbolNamed:@"star.square.on.square"
                                               pointSize:kFilterSymbolPointSize
                                             description:subscribed.label];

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
    return [NSImage anonymousAvatarWithSize:NSMakeSize(kToolbarAvatarEdgeLength, kToolbarAvatarEdgeLength)];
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

    @weakify(self);
    [NSAnimationContext runAnimationGroup:^(NSAnimationContext *context) {
        context.duration = 0.25;
        context.timingFunction = [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseInEaseOut];

        @strongify(self);
        self.playerViewBottomConstraint.animator.constant = newConstant;

    } completionHandler:nil];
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

// Sent by the Find item in the Edit menu, so Command-F works whatever holds focus.
- (void)showSearchBar:(id)sender {
    if (self.searchViewController.isVisible) {
        [self.searchViewController beginEditing];
        return;
    }

    [self setSearchBarVisible:YES];
}

- (void)searchViewControllerWantsDismissal:(CCNSearchViewController *)searchViewController {
    [self dismissSearchBar];
}

// Escape reaches the controller through the responder chain, so it works whether or not the caret
// still sits in the search field. An expanded channel gives way before the search bar does, because it
// is the inner of the two, and a second Escape then closes the bar.
- (void)cancelOperation:(id)sender {
    if ([self.gridViewController collapseOpenDetailView]) {
        return;
    }

    if (self.searchViewController.isVisible) {
        [self dismissSearchBar];
    }
}

- (void)dismissSearchBar {
    [self.searchViewController reset];
    [self setSearchBarVisible:NO];
}

// The bar slides down from behind the title bar and the podcasts pass behind it, as they do behind the
// title bar and the player. The grid stays where it is and only the room to scroll the first row clear
// of the bar changes.
- (void)setSearchBarVisible:(BOOL)searchVisible {
    if (self.searchViewController.isVisible == searchVisible) {
        return;
    }

    self.searchViewController.isVisible = searchVisible;

    // Hidden, the bar sits its own height above the window so the translucent toolbar cannot show it
    // through. Visible, it sits directly below the title bar.
    let newConstant = (searchVisible ? self.view.window.titlebarHeight : -kCCNSearchViewHeight);
    self.searchBarInset = (searchVisible ? kCCNSearchViewHeight : 0.0);
    [self.view setNeedsLayout:YES];

    @weakify(self);
    [NSAnimationContext runAnimationGroup:^(NSAnimationContext *context) {
        context.duration = 0.25;
        context.timingFunction = [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseInEaseOut];

        @strongify(self);
        self.searchViewTopConstraint.animator.constant = newConstant;

    } completionHandler:^{
        @strongify(self);
        if (searchVisible) {
            [self.searchViewController beginEditing];
        }
        else {
            // The field editor has to let go, otherwise it keeps taking key events for a bar that is
            // no longer on screen.
            [self.view.window makeFirstResponder:nil];
        }
    }];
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
