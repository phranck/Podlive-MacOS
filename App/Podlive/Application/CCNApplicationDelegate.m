//
//  Created by Frank Gregor on 07/06/2017.
//  Copyright © 2017 cocoa:naut. All rights reserved.
//

@import CoreServices;
@import UserNotifications;

#import "CCNApplicationDelegate.h"
#import "CCNChannelGridFlowLayout.h"
#import "CCNApplicationViewController.h"
#import "CCNNotificationCoordinator.h"
#import "CCNNotificationSound.h"
#import "CCNStatusItemController.h"
#import "CCNChannel.h"
#import "CCNPreferencesGeneral.h"
#import "CCNPreferencesAppearance.h"
#import "CCNPreferencesAudio.h"

#import "NSAppearance+Podlive.h"
#import "NSApplication+MainMenu.h"
#import "NSUserDefaults+Podlive.h"
#import "NSViewController+Podlive.h"
#import "NSWindow+Podlive.h"

// How long the app waits for Parse to finish its closing saves before it quits regardless.
static const NSTimeInterval kTerminationTimeout = 3.0;

@interface CCNApplicationDelegate () <UNUserNotificationCenterDelegate>
@property (nonatomic, strong) NSWindow *window;
@property (nonatomic, strong) CCNApplicationViewController *appViewController;

// Held for as long as the app runs, because letting go of it takes the item out of the menu bar.
@property (nonatomic, strong) CCNStatusItemController *statusItemController;
@end


#if DEBUG
#pragma mark - Screenshot session

// Temporary only in the sense that it never ships: the whole block is Debug and only runs when the app
// is launched with -CCNCaptureShots YES, which is what Scripts/screenshots/capture.py does. It puts the
// app into each state a store picture is made from and waits, between them, for the picture to be taken.
//
// The two sides talk over standard output and a signal. A file would be easier and does not work,
// because this app is sandboxed: it cannot write where another process may read it.
static volatile sig_atomic_t _shotWasTaken = 0;

static void CCNListenForTheShutter(void) {
    signal(SIGUSR1, SIG_IGN);

    let source = dispatch_source_create(DISPATCH_SOURCE_TYPE_SIGNAL, SIGUSR1, 0, dispatch_get_main_queue());
    dispatch_source_set_event_handler(source, ^{ _shotWasTaken = 1; });
    dispatch_resume(source);
}

static void CCNSpin(NSTimeInterval seconds) {
    let deadline = [NSDate dateWithTimeIntervalSinceNow:seconds];
    while (deadline.timeIntervalSinceNow > 0) {
        [NSRunLoop.currentRunLoop runMode:NSDefaultRunLoopMode beforeDate:[NSDate dateWithTimeIntervalSinceNow:0.1]];
    }
}

static void CCNAnnounceShot(NSString *state, NSInteger windowNumber) {
    _shotWasTaken = 0;

    fprintf(stdout, "CCNSHOT %s %ld\n", state.UTF8String, (long)windowNumber);
    fflush(stdout);

    // The run loop keeps turning whilst the picture is taken, because a window that stops drawing is
    // caught mid animation.
    let deadline = [NSDate dateWithTimeIntervalSinceNow:30.0];
    while (!_shotWasTaken && deadline.timeIntervalSinceNow > 0) {
        [NSRunLoop.currentRunLoop runMode:NSDefaultRunLoopMode beforeDate:[NSDate dateWithTimeIntervalSinceNow:0.1]];
    }
}

// A covered window hands back whatever was last composited into it, so every window is lifted and given
// a moment to draw before the shutter.
static void CCNShowThenAnnounce(NSWindow *window, NSString *state) {
    [NSApp activateIgnoringOtherApps:YES];
    [window orderFrontRegardless];
    [window makeKeyWindow];
    [window displayIfNeeded];
    CCNSpin(1.2);

    CCNAnnounceShot(state, window.windowNumber);
}
#endif


// MARK: - AppDelegate

@implementation CCNApplicationDelegate

- (void)applicationDidFinishLaunching:(NSNotification *)aNotification {
    // Before the first window is built, so nothing is ever drawn in the wrong appearance and corrected
    // afterwards.
    [NSAppearance applyApplicationAppearance];

    [self setupParse];
    [self setupNotifications];

    [NSApp populateMainMenu];

    // Before the window, so it is built under the policy it will live with. The other way round the
    // window came up and the app was then taken out of the Dock underneath it, which left it standing
    // there inactive and refusing to come forward until something else had been in front in between.
    [self applyApplicationPresence];

    [self openTheWindowIfItBelongsOnScreen];

    [NSNotificationCenter.defaultCenter addObserver:self
                                           selector:@selector(applyApplicationPresence)
                                               name:CCNDidChangeApplicationPresenceNotification
                                             object:nil];

    [CCNUserManager.sharedManager startListening];
    [CCNChannelManager.sharedManager startListening];

    // The silent pushes stay subscribed for now so the two can be compared whilst LiveQuery is on
    // trial. Both routes end in the same notifications, so a duplicate costs one extra refresh.
    [PFPush subscribeToChannelInBackground:CCNParseRealtimeNotifications];

#if DEBUG
    if ([NSUserDefaults.standardUserDefaults boolForKey:@"CCNCaptureShots"]) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            [self runShotSession];
        });
    }
#endif
}

#if DEBUG
// Every state the store pictures are made from, in one run. What differs between runs, the appearance
// and the greyscale setting, arrives as launch arguments, so nothing here writes into the settings.
- (void)runShotSession {
    CCNListenForTheShutter();

    [NSApp setActivationPolicy:NSApplicationActivationPolicyRegular];
    [NSApp activateIgnoringOtherApps:YES];
    [self populateMainWindow];

    // Five podcasts across: five of 156 points, four gaps of 16, and the grid's own inset of 10 either
    // side. The numbers come from CCNChannelGridFlowLayout.
    let size = NSMakeSize((5 * 156.0) + (4 * 16.0) + (2 * 10.0), 860.0);
    let screen = NSScreen.mainScreen.visibleFrame;
    [self.window setFrame:NSMakeRect(NSMidX(screen) - size.width / 2, NSMidY(screen) - size.height / 2, size.width, size.height)
                  display:YES];
    [self.window makeKeyAndOrderFront:nil];

    let prefix = [NSUserDefaults.standardUserDefaults stringForKey:@"CCNShotPrefix"] ?: @"shot";

    // The podcasts are asked for and waited on. A fixed delay photographs an empty grid on a cold start.
    __block BOOL channelsArrived = NO;
    [CCNChannelManager.sharedManager updateWithCompletion:^{ channelsArrived = YES; }];

    let deadline = [NSDate dateWithTimeIntervalSinceNow:60.0];
    while (!channelsArrived && deadline.timeIntervalSinceNow > 0) {
        [NSRunLoop.currentRunLoop runMode:NSDefaultRunLoopMode beforeDate:[NSDate dateWithTimeIntervalSinceNow:0.2]];
    }

    fprintf(stdout, "CCNSHOT-INFO server %s channels %lu live %lu\n",
            CCNConstants.parseServerUrl.UTF8String,
            (unsigned long)[CCNChannelManager.sharedManager channelsForCurrentFilterCriteria].count,
            (unsigned long)CCNChannelManager.sharedManager.liveChannels.count);
    fflush(stdout);

    // The covers arrive one request at a time after the list does.
    CCNSpin(8.0);

    CCNShowThenAnnounce(self.window, [prefix stringByAppendingString:@"-grid"]);

    [self shotDetailView:prefix];
    [self shotPlayer:prefix];
    [self shotInactiveWindow:prefix];
    [self shotPanel:prefix];
    [self shotSettings:prefix];

    [CCNPlayer.sharedInstance stop];
    exit(0);
}

// One podcast opened up, which is the path a click on a cover takes.
- (void)shotDetailView:(NSString *)prefix {
    id grid = [self.appViewController valueForKey:@"gridViewController"];
    NSCollectionView *collectionView = [grid valueForKey:@"collectionView"];
    if (!collectionView || collectionView.numberOfSections == 0) {
        return;
    }

    let indexPath = [NSIndexPath indexPathForItem:0 inSection:0];
    [collectionView selectItemsAtIndexPaths:[NSSet setWithObject:indexPath] scrollPosition:NSCollectionViewScrollPositionTop];
    [(id<NSCollectionViewDelegate>)grid collectionView:collectionView didSelectItemsAtIndexPaths:[NSSet setWithObject:indexPath]];
    CCNSpin(3.0);

    // Temporary, for the report that the offline heading stands in the middle of an opened live
    // podcast: the three frames that decide where each of them lands.
    {
        let layout = collectionView.collectionViewLayout;
        let selected = [layout layoutAttributesForItemAtIndexPath:indexPath];
        let offlineHeader = [layout layoutAttributesForSupplementaryViewOfKind:NSCollectionElementKindSectionHeader
                                                                  atIndexPath:[NSIndexPath indexPathForItem:0 inSection:1]];
        let detail = [layout layoutAttributesForSupplementaryViewOfKind:CCNCollectionElementKindItemDetail atIndexPath:indexPath];
        fprintf(stdout, "CCNSHOT-INFO selected %s | offline header %s (zIndex %ld) | detail %s (zIndex %ld)\n",
                NSStringFromRect(selected.frame).UTF8String,
                NSStringFromRect(offlineHeader.frame).UTF8String, (long)offlineHeader.zIndex,
                NSStringFromRect(detail.frame).UTF8String, (long)detail.zIndex);
        fflush(stdout);
    }

    CCNShowThenAnnounce(self.window, [prefix stringByAppendingString:@"-detail"]);

    [grid performSelector:@selector(collapseOpenDetailView)];
    CCNSpin(1.5);
}

// The bar, with the sound all the way down. The analyser still moves, because it watches the sound
// before the volume reaches it.
- (void)shotPlayer:(NSString *)prefix {
    let live = CCNChannelManager.sharedManager.liveChannels.firstObject;
    if (!live) {
        return;
    }

    CCNPlayer.sharedInstance.volume = 0.0;
    [CCNPlayer.sharedInstance setupPlayerWithChannel:live];
    CCNSpin(14.0);
    CCNPlayer.sharedInstance.volume = 0.0;

    CCNShowThenAnnounce(self.window, [prefix stringByAppendingString:@"-player"]);
}

// What the greyscale setting does shows only whilst the window is not the one in use, so a second
// window takes the focus and sits in a corner rather than over the picture.
- (void)shotInactiveWindow:(NSString *)prefix {
    if (!NSUserDefaults.standardUserDefaults.desaturatesWhenWindowIsInactive) {
        return;
    }

    let corner = NSScreen.mainScreen.visibleFrame;
    let helper = [[NSWindow alloc] initWithContentRect:NSMakeRect(NSMinX(corner) + 4, NSMinY(corner) + 4, 60, 40)
                                             styleMask:NSWindowStyleMaskTitled
                                               backing:NSBackingStoreBuffered
                                                 defer:NO];
    [helper makeKeyAndOrderFront:nil];
    CCNSpin(2.0);

    // Lifted but never made key, because being out of use is the whole point of this picture.
    [self.window orderFrontRegardless];
    CCNSpin(1.0);
    CCNAnnounceShot([prefix stringByAppendingString:@"-greyscale"], self.window.windowNumber);

    [helper close];
    [self.window makeKeyAndOrderFront:nil];
    CCNSpin(1.0);
}

- (void)shotPanel:(NSString *)prefix {
    if (!self.statusItemController) {
        return;
    }

    [self.statusItemController performSelector:@selector(toggleThePanel:) withObject:nil];
    CCNSpin(2.5);

    for (NSWindow *window in NSApp.windows) {
        if ([window.className containsString:@"StatusMenuPanel"] && window.isVisible) {
            CCNShowThenAnnounce(window, [prefix stringByAppendingString:@"-panel"]);
        }
    }

    [self.statusItemController performSelector:@selector(toggleThePanel:) withObject:nil];
    CCNSpin(1.0);
}

- (void)shotSettings:(NSString *)prefix {
    [self populatePreferencesWindow:nil];
    CCNSpin(3.0);

    for (NSWindow *window in NSApp.windows) {
        if ([window.className containsString:@"Preferences"]) {
            CCNShowThenAnnounce(window, [prefix stringByAppendingString:@"-settings"]);
            return;
        }
    }
}
#endif

- (NSApplicationTerminateReply)applicationShouldTerminate:(NSApplication *)sender {
    __block BOOL didReply = NO;
    void (^replyToTermination)(void) = ^{
        if (didReply) {
            return;
        }
        didReply = YES;
        [NSApp replyToApplicationShouldTerminate:YES];
    };

    // Every step below waits on Parse over the network. A request that never comes back would leave
    // the app sitting in NSTerminateLater with no window and no way to quit, so the timeout answers
    // in its place and costs at most one unsaved installation.
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(kTerminationTimeout * NSEC_PER_SEC)), dispatch_get_main_queue(), replyToTermination);

    [PFPush unsubscribeFromChannelInBackground:CCNParseRealtimeNotifications block:^(BOOL unsubscribed, NSError * _Nullable unsubscribeError) {
        if (!unsubscribed) {
            CCNLogError(@"could not unsubscribe from channel '%@': %@", CCNParseRealtimeNotifications, unsubscribeError.localizedDescription);
        }

        [PFUser.currentUser saveInBackgroundWithBlock:^(BOOL userSaved, NSError *userError) {
            if (!userSaved) {
                CCNLogError(@"could not save the current user on termination: %@", userError.localizedDescription);
                replyToTermination();
                return;
            }

            [PFInstallation.currentInstallation saveInBackgroundWithBlock:^(BOOL installationSaved, NSError *installationError) {
                if (!installationSaved) {
                    CCNLogError(@"could not save the current installation on termination: %@", installationError.localizedDescription);
                }
                replyToTermination();
            }];
        }];
    }];

    return NSTerminateLater;
}

- (void)applicationWillTerminate:(NSNotification *)aNotification {
    // Read from the window rather than noted as it is closed and opened, because this is the one moment
    // the answer is wanted and the window itself knows it.
    NSUserDefaults.standardUserDefaults.mainWindowWasOpen = self.window.isVisible;

    [CCNUserManager.sharedManager stopListening];
    [CCNChannelManager.sharedManager stopListening];

    let isAnonymousUser = [PFAnonymousUtils isLinkedWithUser:PFUser.currentUser];
    if (isAnonymousUser) {
        // if the user isn't logged in (anonymous) we have to keep the
        // last selected filter criteria in user defaults set to CCNGridViewFilterCriteriaAvailable
        CCNChannelManager.sharedManager.channelFilterCriteria = CCNChannelFilterCriteriaAvailable;
    }
}

- (void)application:(NSApplication *)application didRegisterForRemoteNotificationsWithDeviceToken:(NSData *)deviceToken {
    let currentInstallation = PFInstallation.currentInstallation;
    [currentInstallation setDeviceTokenFromData:deviceToken];
    [currentInstallation saveInBackgroundWithBlock:^(BOOL succeeded, NSError *error) {
        if (succeeded) {
            CCNLog(@"successfully registered for push notifications with token: %@", deviceToken);
        }
        else {
            CCNLog(@"registration for push notifications failed: %@", error);
        }
        [CCNUserManager.sharedManager saveAnonymousUser];
    }];
}

- (void)application:(NSApplication *)application didFailToRegisterForRemoteNotificationsWithError:(NSError *)error {
    CCNLog(@"didFailToRegisterForRemoteNotificationsWithError: %@", error);
    [CCNUserManager.sharedManager saveAnonymousUser];
}

- (void)application:(NSApplication *)application didReceiveRemoteNotification:(NSDictionary<NSString *, id> *)userInfo {
    CCNLog(@"didReceiveRemoteNotification: %@", userInfo);


    // Only whilst Podlive is behind something else, which for something living in the menu bar is nearly
    // always. In front, the notification goes through
    // -userNotificationCenter:willPresentNotification:, which asks for it without a sound and makes the
    // same one there.
    if (!NSApp.isActive) {
        [self playChosenSoundUnlessTheSystemDoes:userInfo];
    }

    let notificationCoordinator = [CCNNotificationCoordinator coordinatorWithRemoteNotification:userInfo];
    [notificationCoordinator handleRemoteNotification];
}

/**
 Plays the sound somebody chose, where the notification arriving makes none of its own.

 macOS ignores the sound a payload names and plays its own alert sound instead, wherever the file is
 put, so the server leaves the sound out of what it sends to a Mac and Podlive makes it here. That is
 the whole of it: whilst Podlive runs, which for something living in the menu bar is nearly always, a
 podcast going live sounds the way its listener chose.

 Two things stop it. A payload that does name a sound is one macOS is already sounding, and a second
 sound over it is what this is called to avoid. Podlive's notification sound switched off in System
 Settings is a request for silence, and swapping one sound for another is not a way round it.

 Issue #16 holds the measurements.
 */
- (void)playChosenSoundUnlessTheSystemDoes:(NSDictionary<NSString *, id> *)userInfo {
    let aps = (NSDictionary<NSString *, id> *)userInfo[kRemoteNotificationApsKey];

    // A silent push shows nothing, so nothing should be heard. Only an alert carries something to hear.
    if (!aps[kRemoteNotificationAlertKey]) {
        return;
    }

    if (aps[kRemoteNotificationSoundKey]) {
        return;
    }

    @weakify(self);
    [UNUserNotificationCenter.currentNotificationCenter getNotificationSettingsWithCompletionHandler:^(UNNotificationSettings *settings) {
        @strongify(self);
        if (settings.soundSetting != UNNotificationSettingEnabled) {
            return;
        }

        [self playChosenSound];
    }];
}

- (void)playChosenSound {
    dispatch_async(dispatch_get_main_queue(), ^{
        [CCNNotificationSound.selectedSound play];
    });
}

// MARK: - UNUserNotificationCenterDelegate

// macOS keeps a notification to itself whilst the app it belongs to is in front. A podcast going live
// is worth seeing either way, because the window is often behind something else rather than closed.
//
// This is also the one moment Podlive decides what is heard, because whilst it is in front the system
// asks it how the notification should be presented. The alert is asked for without a sound and the
// chosen one is played in its place, which is the only way the setting in Settings/Audio can be heard at
// all: a push names a sound and macOS plays its own alert sound regardless, so anywhere else the two
// would either disagree or sound one after the other.
//
// Somebody who has switched Podlive's sound off in System Settings hears neither. That setting says
// Podlive's notifications are to be silent, and replacing one sound with another is not a way round it.
- (void)userNotificationCenter:(UNUserNotificationCenter *)center
       willPresentNotification:(UNNotification *)notification
         withCompletionHandler:(void (^)(UNNotificationPresentationOptions options))completionHandler {
    @weakify(self);
    [UNUserNotificationCenter.currentNotificationCenter getNotificationSettingsWithCompletionHandler:^(UNNotificationSettings *settings) {
        @strongify(self);

        if (settings.soundSetting == UNNotificationSettingEnabled) {
            [self playChosenSound];
        }

        completionHandler(UNNotificationPresentationOptionBanner | UNNotificationPresentationOptionList);
    }];
}

- (void)userNotificationCenter:(UNUserNotificationCenter *)center
didReceiveNotificationResponse:(UNNotificationResponse *)response
         withCompletionHandler:(void (^)(void))completionHandler {
    // Dismissing a notification is not a request to listen to anything.
    if ([response.actionIdentifier isEqualToString:UNNotificationDefaultActionIdentifier]) {
        [self playChannelNamedInNotificationUserInfo:response.notification.request.content.userInfo];
    }

    completionHandler();
}

// Clicking the notification is a request to listen, so the window comes up and the podcast starts on
// its own. The click may be what launched the app, in which case no channel is loaded yet and the
// manager fetches the list before it can answer.
- (void)playChannelNamedInNotificationUserInfo:(NSDictionary<NSString *, id> *)userInfo {
    let payload = (NSDictionary<NSString *, id> *)userInfo[kRemoteNotificationPayloadKey];
    let channelId = (NSString *)payload[kUserInfoChannelIdKey];
    if (![channelId isKindOfClass:NSString.class]) {
        CCNLogError(@"notification carries no channel id: %@", userInfo);
        return;
    }

    [NSApp activate];
    [self populateMainWindow];

    [CCNChannelManager.sharedManager loadChannelWithId:channelId completion:^(CCNChannel *channel) {
        if (!channel) {
            CCNLogError(@"notification names a channel that is not in the list: %@", channelId);
            return;
        }

        [CCNPlayer.sharedInstance setupPlayerWithChannel:channel];
    }];
}

// MARK: - NSApplicationDelegate

- (BOOL)applicationShouldHandleReopen:(NSApplication *)sender hasVisibleWindows:(BOOL)flag {
    if (!flag){
        [[self window] makeKeyAndOrderFront:self];
    }

    [NSApp activateIgnoringOtherApps:YES];
    [self populateMainWindow];

    return YES;
}

// MARK: - Setup

/**
 Opens the window where it was open when Podlive last quit, unless this is a login.

 Two things decide it. Somebody who closed the window and quit wants Podlive in the menu bar rather than
 a window in front of what they are doing, which is what the stored state answers. And a launch at login
 opens nothing at all, whatever was stored: nobody logs in to be handed a window, and the app is in the
 menu bar waiting either way.

 What is opened comes forward, which is what an application does when somebody asks for it. Without that
 the window stood there belonging to an application nobody had activated, and where Podlive lives in the
 menu bar alone a click on it does not put that right the way it would for an ordinary application.
 */
- (void)openTheWindowIfItBelongsOnScreen {
    if (!NSUserDefaults.standardUserDefaults.mainWindowWasOpen || [self wasLaunchedAtLogin]) {
        return;
    }

    [self populateMainWindow];
    [NSApp activate];
}

// Whether macOS started Podlive because somebody logged in rather than because they asked for it. The
// event that starts an application says so, and it is the only place it is said.
- (BOOL)wasLaunchedAtLogin {
    let event = NSAppleEventManager.sharedAppleEventManager.currentAppleEvent;
    if (event.eventClass != kCoreEventClass || event.eventID != kAEOpenApplication) {
        return NO;
    }

    return ([event paramDescriptorForKeyword:keyAEPropData].enumCodeValue == keyAELaunchedAsLogInItem);
}

/**
 Puts Podlive where the settings say it belongs.

 Two things follow from that: the Dock icon and the app switcher, which are the activation policy, and
 the menu bar item, which is here whilst this object holds one. Both are set rather than compared,
 because this runs at launch as well as on a change and there is nothing to compare against the first
 time.
 */
- (void)applyApplicationPresence {
    let presence = NSUserDefaults.standardUserDefaults.applicationPresence;

    let wantedPolicy = (presence == CCNApplicationPresenceMenuBar
                        ? NSApplicationActivationPolicyAccessory
                        : NSApplicationActivationPolicyRegular);

    // Only where it actually changes. Asking for the policy the app already has still takes the app out
    // of the running order and puts it back, which costs an activation for nothing.
    if (NSApp.activationPolicy != wantedPolicy) {
        [NSApp setActivationPolicy:wantedPolicy];

        // An app that has just changed what kind of application it is has no place in the running order
        // yet, in either direction, and a window standing open belongs to an app that is not active.
        // Asked for only where there is a window, because an app with none has nothing to come forward
        // with and would be pushing itself in front of whatever the person is doing.
        if (self.window.isVisible) {
            [NSApp activate];
            [self.window makeKeyAndOrderFront:self];
        }
    }

    let wantsMenuBarItem = (presence != CCNApplicationPresenceDock);
    if (wantsMenuBarItem && !self.statusItemController) {
        self.statusItemController = CCNStatusItemController.new;
        return;
    }

    if (!wantsMenuBarItem && self.statusItemController) {
        [self.statusItemController removeFromMenuBar];
        self.statusItemController = nil;
    }
}

- (void)setupParse {
    let parseConfiguration = [ParseClientConfiguration configurationWithBlock:^(id<ParseMutableClientConfiguration> configuration) {
        configuration.applicationId = CCNConstants.parseApplicationId;
        configuration.clientKey     = CCNConstants.parseClientKey;
        configuration.server        = CCNConstants.parseServerUrl;
        CCNLog(@"using parse server: %@", configuration.server);
    }];
    [Parse initializeWithConfiguration:parseConfiguration];

    if (!PFUser.currentUser) {
        [PFUser enableAutomaticUser];
    }

    if ([PFAnonymousUtils isLinkedWithUser:[PFUser currentUser]]) {
        [PFUser.currentUser fetchInBackground];
        CCNLog(@"installation: %@", PFInstallation.currentInstallation);
    };
}

// The server sends a visible push to everybody following a channel the moment it goes to preshow or
// live. macOS shows none of it until the app has asked for permission through UNUserNotificationCenter:
// the types handed to -registerForRemoteNotificationTypes: are ignored, the device token still arrives,
// and every alert is then dropped without a word.
- (void)setupNotifications {
    let notificationCenter = UNUserNotificationCenter.currentNotificationCenter;

    // Set before the request, because a notification somebody clicked to launch the app is delivered as
    // soon as there is a delegate to take it.
    notificationCenter.delegate = self;

    [notificationCenter requestAuthorizationWithOptions:(UNAuthorizationOptionAlert | UNAuthorizationOptionSound)
                                      completionHandler:^(BOOL granted, NSError *error) {
        if (error) {
            CCNLogError(@"could not ask for notification authorization: %@", error.localizedDescription);
        }

        // Registering regardless of the answer: the device token is what ties this installation to the
        // server, and somebody who refuses now may allow it later in System Settings.
        dispatch_async(dispatch_get_main_queue(), ^{
            [NSApp registerForRemoteNotifications];
        });
    }];
}

// MARK: - Custom Accessors

- (CCNPlayerViewController *)playerViewController {
    return [self.appViewController valueForKeyPath:@"playerViewController"];
}

// MARK: - IBOutlets

// The settings belong to the application rather than to its window, which is what lets them be opened
// from the menu bar whilst no window is standing. Reached through the window, they could not be opened
// before it had been built at least once.
- (void)populatePreferencesWindow:(id)sender {
    [self.preferences showPreferencesWindow];
}

- (CCNPreferencesWindowController *)preferences {
    static dispatch_once_t onceToken;
    static CCNPreferencesWindowController *preferences = nil;

    // CCNPreferencesSync is left out because nothing is behind its buttons yet, and a pane that does
    // nothing is worse than one that is not offered.
    dispatch_once(&onceToken, ^{
        preferences = CCNPreferencesWindowController.new;

        [preferences setPreferencesViewControllers:@[
            CCNPreferencesGeneral.new,
            CCNPreferencesAppearance.new,
            CCNPreferencesAudio.new
        ]];
    });

    return preferences;
}

- (void)populateMainWindow {
    if (self.window) {
        if (self.window.isVisible) {
            return;
        }

        if (!self.window.isKeyWindow) {
            [self.window makeKeyAndOrderFront:self];
            return;
        }
    }

    if (!self.appViewController) {
        self.appViewController = CCNApplicationViewController.viewController;
    }
    
    self.window = [NSWindow mainWindowWithContentViewController:self.appViewController];

    @weakify(self);
    [NSAnimationContext runAnimationGroup:^(NSAnimationContext *context) {
        context.duration = 0.42;
        context.timingFunction = [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseInEaseOut];

        @strongify(self);
        self.window.animator.alphaValue = 1.0;

    } completionHandler:nil];
}

@end
