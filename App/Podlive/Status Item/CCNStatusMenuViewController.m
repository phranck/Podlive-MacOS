//
//  Created by Frank Gregor on 18/09/2026.
//  Copyright © 2026 cocoa:naut. All rights reserved.
//

#import "CCNStatusMenuViewController.h"
#import "CCNStatusMenuRow.h"

#import "CCNApplicationDelegate.h"
#import "CCNChannel.h"

#import "NSApplication+Tools.h"
#import "NSFont+Podlive.h"
#import "NSTextField+Tools.h"

// How wide the panel stands. Wide enough for a podcast name beside its listener count, and narrow
// enough to read as something hanging off the menu bar rather than as a second window.
static const CGFloat kPanelWidth = 300.0;

// The panel keeps kCCNGridEdgePadding between its edge and its rows, which is the distance the grid
// keeps from the window's edge.
//
// The gap between two rows, and the wider one between the list and what is not part of it.
static const CGFloat kRowGap = 2.0;
static const CGFloat kSectionGap = 8.0;

static const CGFloat kHeaderHeight = 20.0;
static const CGFloat kHeaderFontSize = 11.0;
static const CGFloat kEmptyStateFontSize = 13.0;
static const CGFloat kEmptyStateHeight = 32.0;

// How many podcasts the panel lists before it sends the rest to the window. A panel taller than the
// screen is not a panel, and at this many the window is the better place to look anyway.
static const NSUInteger kMaximumChannelRows = 8;


@interface CCNStatusMenuViewController ()
@property (nonatomic, strong) NSStackView *rootStack;
@property (nonatomic, strong) NSMutableArray<CCNStatusMenuChannelRow *> *channelRows;
@end

@implementation CCNStatusMenuViewController

- (instancetype)init {
    self = [super initWithNibName:nil bundle:nil];
    if (!self) return nil;

    _channelRows = NSMutableArray.new;

    return self;
}

- (void)dealloc {
    [NSNotificationCenter.defaultCenter removeObserver:self];
}

// MARK: - NSViewController

- (void)loadView {
    let view = NSView.new;
    view.translatesAutoresizingMaskIntoConstraints = NO;

    let rootStack = NSStackView.new;
    rootStack.translatesAutoresizingMaskIntoConstraints = NO;
    rootStack.orientation = NSUserInterfaceLayoutOrientationVertical;
    rootStack.alignment = NSLayoutAttributeLeading;
    rootStack.spacing = kRowGap;
    self.rootStack = rootStack;
    [view addSubview:rootStack];

    [NSLayoutConstraint activateConstraints:@[
        [view.widthAnchor constraintEqualToConstant:kPanelWidth],

        [rootStack.topAnchor constraintEqualToAnchor:view.topAnchor constant:kCCNGridEdgePadding],
        [rootStack.bottomAnchor constraintEqualToAnchor:view.bottomAnchor constant:-kCCNGridEdgePadding],
        [rootStack.leadingAnchor constraintEqualToAnchor:view.leadingAnchor constant:kCCNGridEdgePadding],
        [rootStack.trailingAnchor constraintEqualToAnchor:view.trailingAnchor constant:-kCCNGridEdgePadding],
    ]];

    self.view = view;
}

- (void)viewDidLoad {
    [super viewDidLoad];

    [self setupNotifications];
    [self reload];
}

// MARK: - Setup

// The player is shared, so what the window starts shows here and the other way round. Every one of
// these changes which row carries the mark, and none of them changes which podcasts are on air.
- (void)setupNotifications {
    let notificationCenter = NSNotificationCenter.defaultCenter;
    for (NSString *theName in @[ CCNPlayerDidStartPlayingNotification,
                                 CCNPlayerDidChangedChannelNotification,
                                 CCNPlayerDidPausePlayingNotification,
                                 CCNPlayerDidResumePlayingNotification,
                                 CCNPlayerDidStopPlayingNotification ]) {
        [notificationCenter addObserver:self selector:@selector(updatePlayingMarks) name:theName object:nil];
    }
}

// MARK: - API

- (void)reload {
    [self.channelRows removeAllObjects];

    // Over a copy, because taking a view out of its superview is what takes it out of the stack's own
    // list, and that is the list being walked.
    for (NSView *theView in [self.rootStack.arrangedSubviews copy]) {
        [theView removeFromSuperview];
    }

    let liveChannels = CCNChannelManager.sharedManager.liveChannels ?: @[];
    if (liveChannels.count == 0) {
        [self addEmptyState];
    }
    else {
        [self addHeaderForCount:liveChannels.count];
        [self addRowsForChannels:liveChannels];
    }

    [self addSeparator];
    [self addActions];
    [self updatePlayingMarks];

    // The popover reads its size from here, and the panel stands a different height every time the list
    // it was built from is a different length.
    [self.view layoutSubtreeIfNeeded];
    self.preferredContentSize = self.view.fittingSize;
}

// MARK: - Building the panel

- (void)addHeaderForCount:(NSUInteger)liveCount {
    // The wording the grid's own section header uses, so the panel and the window say the same thing
    // about the same list.
    let format = (liveCount == 1
                  ? NSLocalizedString(@"%@ live stream", @"Grid Section Header, singular")
                  : NSLocalizedString(@"%@ live streams", @"Grid Section Header, plural"));

    let header = NSTextField.podliveLabel;
    header.font = [NSFont fontWithName:NSFont.podliveMediumFontName size:kHeaderFontSize];
    header.textColor = NSColor.secondaryLabelColor;
    header.stringValue = [[NSString stringWithFormat:format, @(liveCount)] uppercaseString];

    [self addView:header height:kHeaderHeight];
}

- (void)addEmptyState {
    let label = NSTextField.podliveLabel;
    label.font = [NSFont fontWithName:NSFont.podliveRegularFontName size:kEmptyStateFontSize];
    label.textColor = NSColor.secondaryLabelColor;
    label.stringValue = NSLocalizedString(@"Nobody is live right now", @"Status menu, empty list");

    [self addView:label height:kEmptyStateHeight];
}

- (void)addRowsForChannels:(NSArray<CCNChannel *> *)channels {
    let shown = MIN(channels.count, kMaximumChannelRows);

    @weakify(self);
    for (NSUInteger index = 0; index < shown; index++) {
        let theChannel = channels[index];

        let row = [CCNStatusMenuChannelRow rowForChannel:theChannel];
        row.actionHandler = ^{
            @strongify(self);
            [CCNPlayer.sharedInstance setupPlayerWithChannel:theChannel];
            [self closeThePanel];
        };

        [self.channelRows addObject:row];
        [self addView:row height:kCCNStatusMenuChannelRowHeight];
    }

    if (channels.count <= kMaximumChannelRows) {
        return;
    }

    let overflowRow = [CCNStatusMenuActionRow rowWithTitle:NSLocalizedString(@"Show them all in the window", @"Status menu, more live podcasts than the panel lists")];
    overflowRow.actionHandler = ^{
        @strongify(self);
        [self openTheWindow];
    };
    [self addView:overflowRow height:kCCNStatusMenuActionRowHeight];
}

- (void)addSeparator {
    let separator = NSBox.new;
    separator.translatesAutoresizingMaskIntoConstraints = NO;
    separator.boxType = NSBoxSeparator;

    [self.rootStack setCustomSpacing:kSectionGap afterView:self.rootStack.arrangedSubviews.lastObject];
    [self addView:separator height:1.0];
    [self.rootStack setCustomSpacing:kSectionGap afterView:separator];
}

- (void)addActions {
    let applicationName = NSApplication.applicationName;

    @weakify(self);

    let openRow = [CCNStatusMenuActionRow rowWithTitle:[NSString stringWithFormat:NSLocalizedString(@"Open %@", @"Status menu, opens the main window"), applicationName]];
    openRow.actionHandler = ^{
        @strongify(self);
        [self openTheWindow];
    };
    [self addView:openRow height:kCCNStatusMenuActionRowHeight];

    let preferencesRow = [CCNStatusMenuActionRow rowWithTitle:NSLocalizedString(@"Preferences…", @"Main Menu Item Title")];
    preferencesRow.actionHandler = ^{
        @strongify(self);
        [NSApp activateIgnoringOtherApps:YES];
        [(CCNApplicationDelegate *)NSApp.delegate populatePreferencesWindow:self];
        [self closeThePanel];
    };
    [self addView:preferencesRow height:kCCNStatusMenuActionRowHeight];

    let quitRow = [CCNStatusMenuActionRow rowWithTitle:[NSString stringWithFormat:NSLocalizedString(@"Quit %@", @"Main Menu Item Title"), applicationName]];
    quitRow.actionHandler = ^{
        @strongify(self);
        [self closeThePanel];
        [NSApp terminate:self];
    };
    [self addView:quitRow height:kCCNStatusMenuActionRowHeight];
}

// Every row spans the panel. A stack view sizes what it holds by what that thing asks for, and a row
// asks for nothing, so both measurements are given here.
- (void)addView:(NSView *)view height:(CGFloat)height {
    view.translatesAutoresizingMaskIntoConstraints = NO;
    [self.rootStack addArrangedSubview:view];

    [NSLayoutConstraint activateConstraints:@[
        [view.widthAnchor constraintEqualToAnchor:self.rootStack.widthAnchor],
        [view.heightAnchor constraintEqualToConstant:height],
    ]];
}

// MARK: - Actions

- (void)openTheWindow {
    [NSApp activateIgnoringOtherApps:YES];
    [(CCNApplicationDelegate *)NSApp.delegate populateMainWindow];
    [self closeThePanel];
}

- (void)closeThePanel {
    if (self.dismissHandler) {
        self.dismissHandler();
    }
}

// MARK: - Notifications

- (void)updatePlayingMarks {
    let player = CCNPlayer.sharedInstance;
    let isSounding = (player.status == CCNPlayerStatusPlaying || player.status == CCNPlayerStatusWaiting);

    for (CCNStatusMenuChannelRow *theRow in self.channelRows) {
        theRow.playing = (isSounding && [player.currentChannel isEqual:theRow.channel]);
    }
}

@end
