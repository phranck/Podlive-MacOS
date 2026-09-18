//
//  Created by Frank Gregor on 25.11.15.
//  Copyright © 2015 cocoa:naut. All rights reserved.
//

#import "NSUserDefaults+Podlive.h"

NSString *const CCNPrefPlayerVolume                        = @"PlayerVolume";
NSString *const CCNPrefVolumePersistanceBehaviour          = @"VolumePersistanceBehaviour";

NSString *const CCNPrefChannelFilterCriteria               = @"ChannelFilterCriteria";
static NSString *const kNotificationSoundKey               = @"NotificationSound";
static NSString *const kDesaturationKey                    = @"DesaturateWhenWindowIsInactive";
static NSString *const kApplicationPresenceKey             = @"ApplicationPresence";

// The key macOS itself reads a preferred language from. Written into the app's own defaults it applies
// to this application alone, which is what the setting offers.
static NSString *const kAppleLanguagesKey                  = @"AppleLanguages";
static NSString *const kMainWindowWasOpenKey               = @"MainWindowWasOpen";
static NSString *const kSpectrumAnalyzerKey                = @"ShowsSpectrumAnalyzer";
static NSString *const kPlayerTintModeKey                  = @"PlayerTintMode";
static NSString *const kSpectrumStyleKey                   = @"SpectrumStyle";

// Which version last had its say. An installation carrying an older one, or none at all, gets what the
// version below decides and then carries its number.
static NSString *const kDecidedInVersionKey                = @"DecidedInVersion";
static NSString *const kTintsPlayerDecorationsKey           = @"TintsPlayerDecorations";

const float kDefaultPlayerVolume = 0.75;

// One key per channel, all of them under the key the global volume already uses. A bare channel
// identifier would put an opaque key at the top level of the defaults beside PlayerVolume and
// ChannelFilterCriteria, where nothing says what it is or which code owns it.
static NSString *CCNPlayerVolumeKeyForChannelId(NSString *channelId) {
    return [NSString stringWithFormat:@"%@.%@", CCNPrefPlayerVolume, channelId];
}

@implementation NSUserDefaults (PodLive)

- (CCNChannelFilterCriteria)channelFilterCriteria {
    if (![self objectForKey:CCNPrefChannelFilterCriteria]) {
        self.channelFilterCriteria = CCNChannelFilterCriteriaAvailable;
    }
    return [self integerForKey:CCNPrefChannelFilterCriteria];
}

- (void)setChannelFilterCriteria:(CCNChannelFilterCriteria)channelFilterCriteria {
    [self setInteger:channelFilterCriteria forKey:CCNPrefChannelFilterCriteria];
    [self synchronize];
}

// A list rather than one code, because that is the shape macOS reads. Following the system means having
// no entry at all rather than an entry naming the system's language, which would freeze whatever it
// happens to be today.
- (NSString *)preferredLanguage {
    NSArray *languages = [self objectForKey:kAppleLanguagesKey];
    if (![languages isKindOfClass:NSArray.class]) {
        return nil;
    }

    NSString *first = languages.firstObject;

    return ([first isKindOfClass:NSString.class] ? first : nil);
}

- (void)setPreferredLanguage:(NSString *)preferredLanguage {
    if (preferredLanguage.length == 0) {
        [self removeObjectForKey:kAppleLanguagesKey];
    }
    else {
        [self setObject:@[ preferredLanguage ] forKey:kAppleLanguagesKey];
    }

    [self synchronize];
}

// An installation that has never quit yet opens the window, so the absent entry has to read as YES
// rather than as the NO that -boolForKey: would give.
- (BOOL)mainWindowWasOpen {
    if (![self objectForKey:kMainWindowWasOpenKey]) {
        return YES;
    }

    return [self boolForKey:kMainWindowWasOpenKey];
}

- (void)setMainWindowWasOpen:(BOOL)mainWindowWasOpen {
    [self setBool:mainWindowWasOpen forKey:kMainWindowWasOpenKey];
    [self synchronize];
}

// An installation that has said nothing is in both places, which is what Podlive has always done, so
// the absent entry reads as that rather than as the Dock alone that -integerForKey: would give.
- (CCNApplicationPresence)applicationPresence {
    if (![self objectForKey:kApplicationPresenceKey]) {
        return CCNApplicationPresenceBoth;
    }

    return [self integerForKey:kApplicationPresenceKey];
}

- (void)setApplicationPresence:(CCNApplicationPresence)applicationPresence {
    if (applicationPresence == self.applicationPresence) {
        return;
    }

    [self setInteger:applicationPresence forKey:kApplicationPresenceKey];
    [self synchronize];

    [NSNotificationCenter.defaultCenter postNotificationName:CCNDidChangeApplicationPresenceNotification object:nil];
}

// Both of these are on unless somebody has said otherwise, so the absent entry has to read as YES
// rather than as the NO that -boolForKey: would give.
- (BOOL)desaturatesWhenWindowIsInactive {
    if (![self objectForKey:kDesaturationKey]) {
        return YES;
    }

    return [self boolForKey:kDesaturationKey];
}

- (void)setDesaturatesWhenWindowIsInactive:(BOOL)desaturates {
    if (desaturates == self.desaturatesWhenWindowIsInactive) {
        return;
    }

    [self setBool:desaturates forKey:kDesaturationKey];
    [self synchronize];

    [NSNotificationCenter.defaultCenter postNotificationName:CCNDidChangeDesaturationSettingNotification object:nil];
}

// An installation that has said nothing follows the cover, which is what the feature is for, so the
// absent entry has to read as that rather than as the nought that -integerForKey: would give.
- (CCNPlayerTintMode)playerTintMode {
    if (![self objectForKey:kPlayerTintModeKey]) {
        return CCNPlayerTintModeDynamic;
    }

    return [self integerForKey:kPlayerTintModeKey];
}

- (void)setPlayerTintMode:(CCNPlayerTintMode)playerTintMode {
    if (playerTintMode == self.playerTintMode) {
        return;
    }

    [self setInteger:playerTintMode forKey:kPlayerTintModeKey];
    [self synchronize];

    [NSNotificationCenter.defaultCenter postNotificationName:CCNDidChangePlayerTintSettingNotification object:nil];
}

- (BOOL)tintsPlayerDecorations {
    return [self boolForKey:kTintsPlayerDecorationsKey];
}

- (void)setTintsPlayerDecorations:(BOOL)tintsPlayerDecorations {
    if (tintsPlayerDecorations == self.tintsPlayerDecorations) {
        return;
    }

    [self setBool:tintsPlayerDecorations forKey:kTintsPlayerDecorationsKey];
    [self synchronize];

    [NSNotificationCenter.defaultCenter postNotificationName:CCNDidChangePlayerTintSettingNotification object:nil];
}

- (BOOL)showsSpectrumAnalyzer {
    if (![self objectForKey:kSpectrumAnalyzerKey]) {
        return YES;
    }

    return [self boolForKey:kSpectrumAnalyzerKey];
}

- (void)setShowsSpectrumAnalyzer:(BOOL)showsSpectrumAnalyzer {
    if (showsSpectrumAnalyzer == self.showsSpectrumAnalyzer) {
        return;
    }

    [self setBool:showsSpectrumAnalyzer forKey:kSpectrumAnalyzerKey];
    [self synchronize];

    [NSNotificationCenter.defaultCenter postNotificationName:CCNDidChangeSpectrumSettingNotification object:nil];
}

// The floor is what an installation that has said nothing gets, which is what -integerForKey: answers
// for an absent entry anyway. Written out rather than left to that, because the two agreeing is a
// coincidence of how the cases are numbered and not something to rely on.
// Once per version, and only for what that version decides anew. Everything else somebody has set stays
// exactly as they set it.
- (void)applyWhatThisVersionDecides {
    NSString *version = NSBundle.mainBundle.infoDictionary[@"CFBundleShortVersionString"];
    if ([[self stringForKey:kDecidedInVersionKey] isEqualToString:version]) {
        return;
    }

    // The analyser stands on the floor again. The other way of drawing it is still there, one click on
    // the analyser away.
    self.spectrumStyle = CCNSpectrumStyleFromTheFloor;

    [self setObject:version forKey:kDecidedInVersionKey];
    [self synchronize];
}

- (CCNSpectrumStyle)spectrumStyle {
    if (![self objectForKey:kSpectrumStyleKey]) {
        return CCNSpectrumStyleFromTheFloor;
    }

    return [self integerForKey:kSpectrumStyleKey];
}

- (void)setSpectrumStyle:(CCNSpectrumStyle)spectrumStyle {
    if (spectrumStyle == self.spectrumStyle) {
        return;
    }

    [self setInteger:spectrumStyle forKey:kSpectrumStyleKey];
    [self synchronize];

    [NSNotificationCenter.defaultCenter postNotificationName:CCNDidChangeSpectrumStyleNotification object:nil];
}

- (NSString *)notificationSoundFileName {
    return [self stringForKey:kNotificationSoundKey];
}

- (void)setNotificationSoundFileName:(NSString *)notificationSoundFileName {
    [self setObject:notificationSoundFileName forKey:kNotificationSoundKey];
    [self synchronize];
}

- (float)playerVolume {
    if (![self objectForKey:CCNPrefPlayerVolume]) {
        self.playerVolume = kDefaultPlayerVolume;
    }
    return [self floatForKey:CCNPrefPlayerVolume];
}

- (void)setPlayerVolume:(float)playerVolume {
    [self setFloat:playerVolume forKey:CCNPrefPlayerVolume];
    [self synchronize];
}

- (CCNPlayerVolumeLevelPersistenceBehaviour)volumeLevelPersistenceBehaviour {
    if (![self objectForKey:CCNPrefVolumePersistanceBehaviour]) {
        self.volumeLevelPersistenceBehaviour = CCNPlayerVolumeLevelPersistenceBehaviourPerChannel;
    }
    return [self integerForKey:CCNPrefVolumePersistanceBehaviour];
}

- (void)setVolumeLevelPersistenceBehaviour:(CCNPlayerVolumeLevelPersistenceBehaviour)volumeLevelPersistenceBehaviour {
    [self setInteger:volumeLevelPersistenceBehaviour forKey:CCNPrefVolumePersistanceBehaviour];
    [self synchronize];
}

- (void)setPlayerVolume:(float)playerVolume forChannelId:(NSString *)channelId {
    [self setFloat:playerVolume forKey:CCNPlayerVolumeKeyForChannelId(channelId)];
    [self synchronize];
}

- (float)playerVolumeForChannelId:(NSString *)channelId {
    let volumeKey = CCNPlayerVolumeKeyForChannelId(channelId);

    if (![self objectForKey:volumeKey]) {
        [self adoptVolumeStoredUnderChannelId:channelId];
    }

    if (![self objectForKey:volumeKey]) {
        [self setPlayerVolume:kDefaultPlayerVolume forChannelId:channelId];
    }

    return [self floatForKey:volumeKey];
}

// An installation that has played this channel before holds its volume under the bare channel
// identifier. That entry is moved the first time the channel is asked about again, so a level somebody
// set is not quietly replaced by the default.
//
// Only a number is taken, because the bare identifier is exactly the sort of key something else could
// own, and this is the one place that could delete it.
- (void)adoptVolumeStoredUnderChannelId:(NSString *)channelId {
    NSNumber *storedVolume = [self objectForKey:channelId];
    if (![storedVolume isKindOfClass:NSNumber.class]) {
        return;
    }

    [self setPlayerVolume:storedVolume.floatValue forChannelId:channelId];
    [self removeObjectForKey:channelId];
    [self synchronize];
}

@end
