//
//  Created by Frank Gregor on 21.09.26.
//  Copyright © 2026 cocoa:naut. All rights reserved.
//

@import UserNotifications;

#import "LWLiveAnnouncer.h"
#import "LWChannelManager.h"
#import "LWChannel.h"
#import "LWChannel+Convenience.h"
#import "LWNotificationSound.h"
#import "NSUserDefaults+Podlive.h"
#import "PFUser+Podlive.h"

// The same keys the backend names in its own push, so the two notifications read identically.
static NSString *const kLiveTitleKeyFormat   = @"channel_state_title_%@";
static NSString *const kLiveMessageKeyFormat = @"channel_state_message_%@";

// What the backend puts in its category, so a notification made here is handled the same way when it
// is clicked.
static NSString *const kChannelStateCategory = @"CHANNEL_STATE_UPDATED";

@interface LWLiveAnnouncer ()
@property (nonatomic, assign) BOOL listening;

/**
 The state each channel was last seen in.

 A channel is recorded the first time it is seen and not announced then, because the app learning
 about a podcast that was already live is not the same as it going live. After that, only a state
 this channel has not been announced in gets a notification, which is what keeps the silent push and
 the LiveQuery update from saying the same thing twice.
 */
@property (nonatomic, strong) NSMutableDictionary<NSString *, NSNumber *> *seenStates;
@end

@implementation LWLiveAnnouncer

+ (LWLiveAnnouncer *)sharedAnnouncer {
    static LWLiveAnnouncer *announcer = nil;
    static dispatch_once_t onceToken;

    dispatch_once(&onceToken, ^{
        announcer = [[LWLiveAnnouncer alloc] initPrivate];
    });

    return announcer;
}

- (instancetype)initPrivate {
    self = [super init];
    if (!self) return nil;

    _seenStates = NSMutableDictionary.new;

    return self;
}

- (void)dealloc {
    [self stopListening];
}

// MARK: - Listening

- (void)startListening {
    if (self.listening) return;

    self.listening = YES;

    [NSNotificationCenter.defaultCenter addObserver:self
                                           selector:@selector(handleChannelStateUpdated:)
                                               name:LWPushNotificationChannelStateUpdated
                                             object:nil];
}

- (void)stopListening {
    if (!self.listening) return;

    self.listening = NO;

    [NSNotificationCenter.defaultCenter removeObserver:self name:LWPushNotificationChannelStateUpdated object:nil];
}

// MARK: - Deciding

- (void)handleChannelStateUpdated:(NSNotification *)notification {
    let channelId = (NSString *)notification.userInfo[kUserInfoChannelIdKey];
    if (![channelId isKindOfClass:NSString.class]) {
        return;
    }

    // The channel itself, because the silent push carries identifiers and nothing a person would read.
    // Asked for past the toolbar segment and the search field, because whether somebody is currently
    // looking at a podcast has nothing to do with whether it just went live.
    @weakify(self);
    [LWChannelManager.sharedManager loadChannelWithId:channelId completion:^(LWChannel *channel) {
        @strongify(self);
        if (!channel) {
            return;
        }

        [self considerChannel:channel];
    }];
}

- (void)considerChannel:(LWChannel *)channel {
    let state = channel.state;
    let previouslySeen = self.seenStates[channel.channelId];
    self.seenStates[channel.channelId] = @(state);

    // Seen for the first time. Whatever it is doing, it was already doing it.
    if (!previouslySeen) {
        return;
    }

    if (previouslySeen.integerValue == state) {
        return;
    }

    if (![self isGoingLiveState:state]) {
        return;
    }

    // A podcast somebody follows is announced by the backend, and saying it again here would show it
    // twice.
    if ([PFUser.currentUser isSubscribedToChannel:channel]) {
        return;
    }

    [self announceChannel:channel];
}

- (BOOL)isGoingLiveState:(LWChannelState)state {
    return (state == LWChannelStateLive || state == LWChannelStatePreshow);
}

// MARK: - Announcing

- (void)announceChannel:(LWChannel *)channel {
    let announcement = NSUserDefaults.standardUserDefaults.otherLiveAnnouncement;
    if (announcement == LWLiveAnnouncementNone) {
        return;
    }

    let content = UNMutableNotificationContent.new;
    content.title = [self titleForChannel:channel];
    content.body = [self messageForChannel:channel];
    content.categoryIdentifier = kChannelStateCategory;

    // What the backend's own payload carries, so clicking either one finds the same podcast.
    content.userInfo = @{ kUserInfoChannelIdKey: channel.channelId };

    // No sound on the notification itself. macOS plays its own alert sound for any notification that
    // asks for one and ignores which was asked for, so the sound is played beside it instead. Issue
    // #16 holds the measurements.
    content.sound = nil;

    // The channel and its state, so the same podcast going live twice replaces its own notification
    // rather than stacking up.
    let identifier = [NSString stringWithFormat:@"live-%@-%ld", channel.channelId, (long)channel.state];
    let request = [UNNotificationRequest requestWithIdentifier:identifier content:content trigger:nil];

    [UNUserNotificationCenter.currentNotificationCenter addNotificationRequest:request withCompletionHandler:^(NSError *error) {
        if (error) {
            LWLogError(@"could not announce '%@': %@", channel.name, error.localizedDescription);
        }
    }];

    if (announcement == LWLiveAnnouncementWithSound) {
        [self playSound];
    }
}

// Only where the system would sound a notification of its own. Podlive's notification sound switched
// off in System Settings is a request for silence, and swapping one sound for another is not a way
// round it.
- (void)playSound {
    [UNUserNotificationCenter.currentNotificationCenter getNotificationSettingsWithCompletionHandler:^(UNNotificationSettings *settings) {
        if (settings.soundSetting != UNNotificationSettingEnabled) {
            return;
        }

        dispatch_async(dispatch_get_main_queue(), ^{
            [[LWNotificationSound selectedSoundForScope:LWLiveAnnouncementScopeOther] play];
        });
    }];
}

// MARK: - The words

- (NSString *)titleForChannel:(LWChannel *)channel {
    return [self localizedStringForKeyFormat:kLiveTitleKeyFormat channel:channel arguments:@[]];
}

- (NSString *)messageForChannel:(LWChannel *)channel {
    return [self localizedStringForKeyFormat:kLiveMessageKeyFormat channel:channel arguments:@[ channel.name ?: @"" ]];
}

// -localizedUserNotificationStringForKey: resolves at the moment the notification is shown, in
// whatever language the system is in then, which is what the backend's title-loc-key does as well.
- (NSString *)localizedStringForKeyFormat:(NSString *)keyFormat channel:(LWChannel *)channel arguments:(NSArray *)arguments {
    let key = [NSString stringWithFormat:keyFormat, [LWChannel stateStringForChannelState:channel.state]];

    return [NSString localizedUserNotificationStringForKey:key arguments:arguments];
}

@end
