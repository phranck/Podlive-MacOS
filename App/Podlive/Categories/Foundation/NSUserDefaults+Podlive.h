//
//  Created by Frank Gregor on 25.11.15.
//  Copyright © 2015 cocoa:naut. All rights reserved.
//

@interface NSUserDefaults (Podlive)

@property (nonatomic, assign) CCNChannelFilterCriteria channelFilterCriteria;

/**
 Whether the avatar, the podcast covers and the title bar buttons are drawn as circles or as squircles.

 A new installation is circled. Setting it posts CCNDidChangeInterfaceShapeNotification.
 */
@property (nonatomic, assign) CCNInterfaceShape interfaceShape;

@property (nonatomic, assign) CCNPlayerVolumeLevelPersistenceBehaviour volumeLevelPersistenceBehaviour;

/**
 The one volume every channel plays at, which is what `volumeLevelPersistenceBehaviour` reaches for in
 its Global setting.
 */
@property (nonatomic, assign) float playerVolume;

/**
 Remembers `playerVolume` for one channel on its own, which is what the Per Podcast setting reaches for.

 @param playerVolume The level, between 0 and 1.
 @param channelId    The channel it belongs to.
 */
- (void)setPlayerVolume:(float)playerVolume forChannelId:(NSString *_Nonnull)channelId;

/**
 The level `channelId` was last played at.

 A channel that has never been played takes `kDefaultPlayerVolume`, and that is stored for it, so the
 answer does not change underneath a caller who asks twice.

 @param channelId The channel to look up.
 @return The level, between 0 and 1.
 */
- (float)playerVolumeForChannelId:(NSString *_Nonnull)channelId;

@end

FOUNDATION_EXPORT const float kDefaultPlayerVolume;
