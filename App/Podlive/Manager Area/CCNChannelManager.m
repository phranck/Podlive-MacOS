//
//  Created by Frank Gregor on 21/04/2017.
//  Copyright © 2017 cocoa:naut. All rights reserved.
//

#import "CCNChannelManager.h"
#import "CCNChannel.h"
#import "CCNImageCache.h"

#import "PFUser+Podlive.h"
#import "NSUserDefaults+Podlive.h"


typedef void (^CCNChannelManagerFetchObjectsCompletion)(NSArray *_Nullable objects, NSError *_Nullable error);
NSString *const CCNDidChangeChannelFilterCriteriaNotification = @"CCNDidChangeChannelFilterCriteriaNotification";
NSString *const CCNDidChangeChannelSearchTermNotification     = @"CCNDidChangeChannelSearchTermNotification";

static const NSStringCompareOptions kSearchCompareOptions = (NSCaseInsensitiveSearch | NSDiacriticInsensitiveSearch);


@interface CCNChannelManager ()
@property (nonatomic, readonly) PFQuery *query;

@property (nullable, nonatomic, strong) NSArray<CCNChannel *> *liveChannels;
@property (nullable, nonatomic, strong) NSArray<CCNChannel *> *offlineChannels;
@end

@implementation CCNChannelManager

CCN_SINGLETON(sharedManager)

- (instancetype)initSingleton {
    self = [super init];
    if (!self) return nil;

    _channelFilterCriteria = NSUserDefaults.standardUserDefaults.channelFilterCriteria;

    return self;
}

// MARK: - API

- (void)updateWithCompletion:(CCNEmptyHandler)completion {
    [self _fetchChannelsWithCompletion:^(NSArray *objects, NSError *error) {
        completion();
    }];
}

- (NSDictionary<NSNumber *,NSArray<CCNChannel *> *> *_Nullable)channelsForCurrentFilterCriteria {
    return @{
        @(CCNChannelSectionLive):    [self visibleChannelsFrom:self.liveChannels],
        @(CCNChannelSectionOffline): [self visibleChannelsFrom:self.offlineChannels]
    };
}

// The segment in the toolbar and the search field narrow the same list, so both are applied here and
// every caller sees the result of the two together rather than having to combine them again.
- (NSArray<CCNChannel *> *)visibleChannelsFrom:(NSArray<CCNChannel *> *)channels {
    let visibleChannels = NSMutableArray.new;

    for (CCNChannel *theChannel in channels) {
        if (self.channelFilterCriteria == CCNChannelFilterCriteriaSubscribed && ![PFUser.currentUser isSubscribedToChannel:theChannel]) {
            continue;
        }

        if (![self channelMatchesSearchTerm:theChannel]) {
            continue;
        }

        [visibleChannels addObject:theChannel];
    }

    return [NSArray arrayWithArray:visibleChannels];
}

// Name and creator are the two fields a grid item puts on screen, so they are the two worth
// searching. A Parse field is absent or NSNull rather than an empty string when it was never filled.
- (BOOL)channelMatchesSearchTerm:(CCNChannel *)channel {
    if (self.searchTerm.length == 0) {
        return YES;
    }

    for (id field in @[ channel.name ?: NSNull.null, channel.creator ?: NSNull.null ]) {
        if (![field isKindOfClass:NSString.class]) {
            continue;
        }

        if ([(NSString *)field rangeOfString:self.searchTerm options:kSearchCompareOptions].location != NSNotFound) {
            return YES;
        }
    }

    return NO;
}

- (CCNChannel *_Nullable)channelWithId:(NSString *_Nonnull)channelId {
    let _channels = self.channelsForCurrentFilterCriteria.allValues;
    let _flattenedChannels = NSMutableArray.new;

    for (NSUInteger idx = 0; idx < _channels.count; idx++) {
        [_flattenedChannels addObjectsFromArray:_channels[idx]];
    }

    for (CCNChannel *theChannel in _flattenedChannels) {
        if ([theChannel.channelId isEqualToString:channelId]) {
            return theChannel;
        }
    }

    return nil;
}

// MARK: - Custom Accessors

- (PFQuery *)query {
    static PFQuery *_query = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        _query =[PFQuery queryWithClassName:@"Channel"];
        [_query whereKey:@"isEnabled" equalTo:@(YES)];
        [_query orderByDescending:@"followerCount"];
        [_query addAscendingOrder:@"name"];
        _query.cachePolicy = kPFCachePolicyNetworkOnly;
        _query.limit = 1000;
    });
    return _query;
}

- (void)setChannelFilterCriteria:(CCNChannelFilterCriteria)channelFilterCriteria {
    _channelFilterCriteria = channelFilterCriteria;
    NSUserDefaults.standardUserDefaults.channelFilterCriteria = _channelFilterCriteria;
    [NSNotificationCenter.defaultCenter postNotificationName:CCNDidChangeChannelFilterCriteriaNotification object:nil];
}

// The search field sends every keystroke, and most of them leave the visible list alone: leading
// spaces, a trailing space, or the same text arriving twice. Those are turned away here so the grid
// is not rebuilt for a result that has not changed.
- (void)setSearchTerm:(NSString *)searchTerm {
    let trimmedTerm = [searchTerm stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    NSString *newTerm = (trimmedTerm.length > 0 ? trimmedTerm : nil);

    if (newTerm == _searchTerm || [newTerm isEqualToString:_searchTerm]) {
        return;
    }

    _searchTerm = [newTerm copy];
    [NSNotificationCenter.defaultCenter postNotificationName:CCNDidChangeChannelSearchTermNotification object:nil];
}

// MARK: - Private Helper

- (void)_fetchChannelsWithCompletion:(CCNChannelManagerFetchObjectsCompletion)completion {
    let serialQueue = dispatch_queue_create("com.cocoanaut.serial-queue", DISPATCH_QUEUE_SERIAL);
    var liveChannels = NSMutableArray.new;
    var offlineChannels = NSMutableArray.new;

    @weakify(self);

    [self.query cancel];
    [self.query findObjectsInBackgroundWithBlock:^(NSArray *objects, NSError *error) {
        dispatch_async(serialQueue, ^{
            @strongify(self);

            for (PFObject *theObject in objects) {
                let theChannel = [CCNChannel channelWithObject:theObject];
                [NSImage cacheImageInBackgroundWithURL:theChannel.coverartThumbnail200URL];

                if (theChannel.isLive) {
                    [liveChannels addObject:theChannel];
                }
                else {
                    [offlineChannels addObject:theChannel];
                }
            }

            CCNLog(@"liveChannels: %@", liveChannels);
            CCNLog(@"offlineChannels: %@", offlineChannels);

            self.liveChannels    = [NSArray arrayWithArray:liveChannels];
            self.offlineChannels = [NSArray arrayWithArray:offlineChannels];
            
            if (completion) {
                completion(nil, nil);
            }
        });
    }];
}

@end
