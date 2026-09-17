//
//  Created by Frank Gregor on 21/04/2017.
//  Copyright © 2017 cocoa:naut. All rights reserved.
//

NS_ASSUME_NONNULL_BEGIN

@class CCNChannel;

typedef void(^CCNEmptyHandler)(void);

typedef NS_ENUM(NSInteger, CCNChannelListSection) {
    CCNChannelSectionLive = 0,
    CCNChannelSectionOffline = 1
};

typedef NS_ENUM(NSInteger, CCNChannelFilterCriteria) {
    CCNChannelFilterCriteriaAvailable = 0,
    CCNChannelFilterCriteriaSubscribed = 1
};

@interface CCNChannelManager : NSObject

+ (instancetype)sharedManager;

@property (nonatomic, assign) CCNChannelFilterCriteria channelFilterCriteria;

/**
 Narrows the channel list to those whose name or creator contains this text.

 Matching ignores case and diacritics. Setting nil or whitespace only clears the search, which is how
 closing the search field puts the grid back. A change posts
 CCNDidChangeChannelSearchTermNotification; setting the same text again posts nothing.
 */
@property (nullable, nonatomic, copy) NSString *searchTerm;

/**
 Opens a LiveQuery subscription on the Channel class and reports what changes as it changes.

 A channel going live, a listener joining or a channel being switched off arrives over the connection
 within the second. The manager turns each into the notification the rest of the app already listens
 for, so nothing above it needs to know where the update came from.
 */
- (void)startListening;

/** Closes the LiveQuery connection. */
- (void)stopListening;

- (void)updateWithCompletion:(CCNEmptyHandler)completion;
- (NSDictionary<NSNumber *,NSArray<CCNChannel *> *> *_Nullable)channelsForCurrentFilterCriteria;
- (CCNChannel *_Nullable)channelWithId:(NSString *_Nonnull)channelId;

@end

FOUNDATION_EXPORT NSString *const CCNDidChangeChannelFilterCriteriaNotification;
FOUNDATION_EXPORT NSString *const CCNDidChangeChannelSearchTermNotification;

NS_ASSUME_NONNULL_END
