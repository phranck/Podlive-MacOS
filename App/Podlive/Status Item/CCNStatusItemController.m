//
//  Created by Frank Gregor on 18/09/2026.
//  Copyright © 2026 cocoa:naut. All rights reserved.
//

#import "CCNStatusItemController.h"
#import "CCNStatusMenuPanel.h"
#import "CCNStatusMenuViewController.h"
#import "CCNChannel.h"

#import "NSApplication+Tools.h"

// The symbol Podlive is known by in the menu bar.
static NSString *const kStatusItemSymbolName = @"waveform.path";

// How large it is drawn. The bar stands 22 points tall on every Mac, and a symbol of this size keeps
// the room around it that the system's own items keep.
static const CGFloat kStatusItemSymbolPointSize = 16.0;


@interface CCNStatusItemController ()
@property (nonatomic, strong) NSStatusItem *statusItem;
@property (nonatomic, strong) CCNStatusMenuPanel *panel;
@property (nonatomic, strong) CCNStatusMenuViewController *menuViewController;
@end

@implementation CCNStatusItemController

- (instancetype)init {
    self = [super init];
    if (!self) return nil;

    [self setupStatusItem];
    [self setupPanel];
    [self setupNotifications];

    // The list may already be in hand, where the window was built first, and this costs nothing where
    // it is: the manager shares one request between everybody who asks at the same moment.
    [self refreshChannels];

    return self;
}

- (void)dealloc {
    [NSNotificationCenter.defaultCenter removeObserver:self];
}

// MARK: - API

- (void)removeFromMenuBar {
    [self.panel dismiss];
    [NSStatusBar.systemStatusBar removeStatusItem:self.statusItem];
    self.statusItem = nil;
}

// MARK: - Setup

- (void)setupStatusItem {
    self.statusItem = [NSStatusBar.systemStatusBar statusItemWithLength:NSVariableStatusItemLength];

    let button = self.statusItem.button;
    button.image = [self menuBarSymbol];
    button.imagePosition = NSImageLeading;
    button.target = self;
    button.action = @selector(toggleThePanel:);

    [self updateLiveCount];
}

- (void)setupPanel {
    let menuViewController = CCNStatusMenuViewController.new;

    @weakify(self);
    menuViewController.dismissHandler = ^{
        @strongify(self);
        [self.panel dismiss];
    };
    self.menuViewController = menuViewController;

    self.panel = [CCNStatusMenuPanel panelWithContentViewController:menuViewController];
}

// A state change is the only thing that alters which podcasts are on air, and the manager reports it
// without having fetched the new list, so the list is asked for here rather than read.
- (void)setupNotifications {
    let notificationCenter = NSNotificationCenter.defaultCenter;
    [notificationCenter addObserver:self selector:@selector(refreshChannels) name:CCNPushNotificationChannelStateUpdated object:nil];
    [notificationCenter addObserver:self selector:@selector(refreshChannels) name:CCNUserSessionRecoveredNotification object:nil];
}

// A template image, so the menu bar draws the symbol in whatever colour it is using at the time. That
// is the one thing a colour baked into the picture cannot follow, and the bar inverts under a dark
// wallpaper as readily as it does under a light one.
- (NSImage *)menuBarSymbol {
    let symbol = [NSImage imageWithSystemSymbolName:kStatusItemSymbolName
                         accessibilityDescription:NSApplication.applicationName];
    if (!symbol) {
        CCNLogError(@"no SF Symbol named '%@' on this system", kStatusItemSymbolName);
        return nil;
    }

    let configuration = [NSImageSymbolConfiguration configurationWithPointSize:kStatusItemSymbolPointSize
                                                                        weight:NSFontWeightRegular];
    let drawn = [symbol imageWithSymbolConfiguration:configuration] ?: symbol;
    drawn.template = YES;

    return drawn;
}

// MARK: - Actions

- (void)toggleThePanel:(id)sender {
    if (self.panel.isVisible) {
        [self.panel dismiss];
        return;
    }

    // Built from the list as it stands the moment it is opened, so the panel never shows what was live
    // when it was last looked at.
    [self.menuViewController reload];
    [self.panel showBelowStatusItemButton:self.statusItem.button];
}

// MARK: - Notifications

- (void)refreshChannels {
    @weakify(self);
    [CCNChannelManager.sharedManager updateWithCompletion:^{
        // The manager answers on the queue it parsed on, and everything below draws.
        dispatch_async(dispatch_get_main_queue(), ^{
            @strongify(self);
            [self updateLiveCount];

            // Only whilst somebody is looking. A panel that is shut is built afresh when it is opened.
            // Shown again rather than only rebuilt, because a list of a different length is a panel of a
            // different height and it hangs from the menu bar by its top edge.
            if (self.panel.isVisible) {
                [self.menuViewController reload];
                [self.panel showBelowStatusItemButton:self.statusItem.button];
            }
        });
    }];
}

// The figure stands beside the symbol whilst anybody is on air, and nothing stands there otherwise, so
// the item is as quiet as the rest of the bar when there is nothing to say.
- (void)updateLiveCount {
    let liveCount = CCNChannelManager.sharedManager.liveChannels.count;

    self.statusItem.button.title = (liveCount > 0
                                    ? [NSString stringWithFormat:@"%lu", (unsigned long)liveCount]
                                    : @"");
}

@end
