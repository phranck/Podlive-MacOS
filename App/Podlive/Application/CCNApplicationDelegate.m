//
//  Created by Frank Gregor on 07/06/2017.
//  Copyright © 2017 cocoa:naut. All rights reserved.
//

#import "CCNApplicationDelegate.h"
#import "CCNApplicationViewController.h"
#import "CCNNotificationCoordinator.h"

#import "NSApplication+MainMenu.h"
#import "NSViewController+Podlive.h"
#import "NSWindow+Podlive.h"

// How long the app waits for Parse to finish its closing saves before it quits regardless.
static const NSTimeInterval kTerminationTimeout = 3.0;

@interface CCNApplicationDelegate ()
@property (nonatomic, strong) NSWindow *window;
@property (nonatomic, strong) CCNApplicationViewController *appViewController;
@end

// MARK: - AppDelegate

@implementation CCNApplicationDelegate

+ (void)load {
    @autoreleasepool {
        let defaults = NSUserDefaults.standardUserDefaults;
        var currentAppearance = NSAppearanceNameAqua;

        // now we check if system is set to "Dark menu bar and Dock"
        let dict = [defaults persistentDomainForName:NSGlobalDomain];
        id interfaceStyle = [dict objectForKey:@"AppleInterfaceStyle"];
        if ([interfaceStyle isKindOfClass:[NSString class]] && [interfaceStyle caseInsensitiveCompare:@"dark"] == NSOrderedSame) {
            currentAppearance = NSAppearanceNameVibrantDark;
        }

        let userDefaults = @{ CCNCurrentAppearance: currentAppearance };
        [defaults registerDefaults:userDefaults];
    }
}

- (void)applicationDidFinishLaunching:(NSNotification *)aNotification {
    [self setupParse];
    [self setupNotifications];

    [NSApp populateMainMenu];
    [self populateMainWindow];

    [CCNUserManager.sharedManager startListening];
    [CCNChannelManager.sharedManager startListening];

    // The silent pushes stay subscribed for now so the two can be compared whilst LiveQuery is on
    // trial. Both routes end in the same notifications, so a duplicate costs one extra refresh.
    [PFPush subscribeToChannelInBackground:CCNParseRealtimeNotifications];
}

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
    let notificationCoordinator = [CCNNotificationCoordinator coordinatorWithRemoteNotification:userInfo];
    [notificationCoordinator handleRemoteNotification];
}

- (BOOL)applicationShouldHandleReopen:(NSApplication *)sender hasVisibleWindows:(BOOL)flag {
    if (!flag){
        [[self window] makeKeyAndOrderFront:self];
    }

    [NSApp activateIgnoringOtherApps:YES];
    [self populateMainWindow];

    return YES;
}

// MARK: - Setup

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

- (void)setupNotifications {
    [NSApp registerForRemoteNotificationTypes:(NSRemoteNotificationTypeAlert | NSRemoteNotificationTypeSound)];
}

// MARK: - Custom Accessors

- (CCNPlayerViewController *)playerViewController {
    return [self.appViewController valueForKeyPath:@"playerViewController"];
}

// MARK: - IBOutlets

- (void)populatePreferencesWindow:(id)sender {
    [self.appViewController showPreferences];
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
