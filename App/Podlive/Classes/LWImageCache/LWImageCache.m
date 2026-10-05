//
//  Created by Frank Gregor on 24/02/2017.
//  Copyright © 2017 LAYERED. All rights reserved.
//

#import "LWImageCache.h"
#import "LWChannel.h"
#import "Podlive-Swift.h"

@import ImageIO;

// The bytes are kept by the system's own HTTP cache, which is what these two size. Measured against
// the covers on the staging server: one is about a megabyte, so this holds a few hundred of them.
static const NSUInteger kURLCacheMemoryCapacity = 16 * 1024 * 1024;
static const NSUInteger kURLCacheDiskCapacity = 512 * 1024 * 1024;

// Decoded images, which is the expensive tier. macOS empties an NSCache under pressure on its own, so
// this only keeps it from growing without limit in the meantime.
static const NSUInteger kMemoryCacheCostLimit = 32 * 1024 * 1024;

// The largest a cover is ever drawn is the 200 point picture in an opened podcast, which is 400 pixels
// on a Retina screen. Anything beyond this is decoded, held and never seen, so the image is brought
// down to it before it is kept.
static const CGFloat kLargestDrawnCoverInPixels = 512.0;


/**
 What a single fetch answers with.

 @param image     The decoded image, or nil where the request failed or its bytes are not an image.
 @param wasCached Whether the bytes came out of the HTTP cache rather than off the network.
 */
typedef void (^LWImageFetchCompletion)(NSImage *_Nullable image, BOOL wasCached);


// What the categories below reach for. Private to this file, because nothing outside it decodes or
// keeps an image.
@interface LWImageCache (Private)
- (NSImage *_Nullable)imageFromData:(NSData *)data;
- (void)keepImage:(NSImage *)image forKey:(NSString *)imageKey;
@end

@interface NSImage (CoverFetching)
+ (NSURLSession *)coverSession;

/**
 Hands the caller what memory holds under a key, or the placeholder where it holds nothing.

 Always on the main queue and always first, so a cover scrolling back into view is there rather than the
 placeholder, and a reused view drops whatever it showed before.

 @return YES where memory held the image, and nothing more needs fetching.
 */
+ (BOOL)answerFromMemoryForKey:(NSString *)imageKey placeholderImage:(NSImage *)placeholderImage prefetchHandler:(LWImageAsyncPrefetchHandler)prefetchHandler;

/**
 Fetches one image, decodes it, and keeps it in memory under a key.

 @param completion Called on the session's queue, with nil where the request failed or the bytes are not
                   an image.
 */
+ (void)fetchImageAtURL:(NSURL *)imageURL keepingItUnder:(NSString *)imageKey completion:(LWImageFetchCompletion)completion;
@end


// MARK: - NSImage+AsyncLoading

@implementation NSImage (AsyncLoading)

+ (void)loadFromURL:(NSURL *_Nonnull)imageURL placeholderImage:(NSImage *_Nonnull)placeholderImage prefetchHandler:(nonnull LWImageAsyncPrefetchHandler)prefetchHandler fetchCompletion:(nonnull LWImageAsyncLoadCompletion)fetchCompletion {
    NSParameterAssert(imageURL != nil);

    let imageKey = imageURL.absoluteString;
    if ([self answerFromMemoryForKey:imageKey placeholderImage:placeholderImage prefetchHandler:prefetchHandler]) {
        return;
    }

    [self fetchImageAtURL:imageURL keepingItUnder:imageKey completion:^(NSImage *image, BOOL wasCached) {
        if (!image) {
            return;
        }

        dispatch_async(dispatch_get_main_queue(), ^{
            fetchCompletion(image, wasCached);
        });
    }];
}

@end


// MARK: - NSImage+ChannelCover

@implementation NSImage (ChannelCover)

+ (void)loadCoverOfChannel:(LWChannel *_Nonnull)channel placeholderImage:(NSImage *_Nonnull)placeholderImage prefetchHandler:(nonnull LWImageAsyncPrefetchHandler)prefetchHandler fetchCompletion:(nonnull LWImageAsyncLoadCompletion)fetchCompletion {
    NSParameterAssert(channel != nil);

    let imageKey = [self coverKeyOfChannel:channel];
    if ([self answerFromMemoryForKey:imageKey placeholderImage:placeholderImage prefetchHandler:prefetchHandler]) {
        return;
    }

    [self coverCandidatesOfChannel:channel completion:^(NSArray<NSURL *> *candidates) {
        [self fetchFirstImageOf:candidates keepingItUnder:imageKey completion:^(NSImage *image, BOOL wasCached) {
            if (!image) {
                return;
            }

            dispatch_async(dispatch_get_main_queue(), ^{
                fetchCompletion(image, wasCached);
            });
        }];
    }];
}

+ (void)cacheCoverOfChannelInBackground:(LWChannel *_Nonnull)channel {
    NSParameterAssert(channel != nil);

    let imageKey = [self coverKeyOfChannel:channel];
    if ([LWImageCache.sharedInstance cachedImageInMemoryForKey:imageKey]) {
        return;
    }

    [self coverCandidatesOfChannel:channel completion:^(NSArray<NSURL *> *candidates) {
        [self fetchFirstImageOf:candidates keepingItUnder:imageKey completion:^(NSImage *image, BOOL wasCached) {}];
    }];
}

// One channel's cover in memory, whichever candidate it came from. The StudioLink address is part of it,
// because a cover the backend imports anew arrives under a new address, and the cover kept under the old
// key would otherwise outlive it for the rest of the session.
+ (NSString *)coverKeyOfChannel:(LWChannel *)channel {
    return [NSString stringWithFormat:@"cover %@ %@", channel.channelId, channel.coverartThumbnail200URL.absoluteString ?: @""];
}

/**
 Where a channel's cover may come from, best first.

 The feed comes first, because podcasters keep their cover current there and rarely return to StudioLink
 once a stream is set up (#131). StudioLink's cover follows, for the podcasts whose feed names none, does
 not answer, or names a picture that will not load.

 @param channel    The podcast.
 @param completion Called with the addresses in order, on whatever thread the feed lookup finished on.
                   The list is empty where a channel has no cover anywhere.
 */
+ (void)coverCandidatesOfChannel:(LWChannel *)channel completion:(void (^)(NSArray<NSURL *> *candidates))completion {
    let studioLinkCovers = (channel.coverartThumbnail200URL ? @[ channel.coverartThumbnail200URL ] : @[]);

    if (!channel.feedURL) {
        completion(studioLinkCovers);
        return;
    }

    [LWFeedCoverResolver.shared coverForFeed:channel.feedURL completionHandler:^(NSURL *feedCover) {
        completion(feedCover ? [@[ feedCover ] arrayByAddingObjectsFromArray:studioLinkCovers] : studioLinkCovers);
    }];
}

// One after the other rather than all at once, because the first that loads is the one shown, and the
// ones behind it are only ever needed where it fails.
+ (void)fetchFirstImageOf:(NSArray<NSURL *> *)candidates keepingItUnder:(NSString *)imageKey completion:(LWImageFetchCompletion)completion {
    if (candidates.count == 0) {
        completion(nil, NO);
        return;
    }

    let remaining = [candidates subarrayWithRange:NSMakeRange(1, candidates.count - 1)];

    [self fetchImageAtURL:candidates.firstObject keepingItUnder:imageKey completion:^(NSImage *image, BOOL wasCached) {
        if (image) {
            completion(image, wasCached);
            return;
        }

        [self fetchFirstImageOf:remaining keepingItUnder:imageKey completion:completion];
    }];
}

@end


// MARK: - NSImage+CoverFetching

@implementation NSImage (CoverFetching)

// One session for every cover, so they share a cache. The default configuration already caches, and the
// two capacities are set here because the shared cache is small and shared with everything else.
+ (NSURLSession *)coverSession {
    static dispatch_once_t onceToken;
    static NSURLSession *_session = nil;

    dispatch_once(&onceToken, ^{
        let configuration = NSURLSessionConfiguration.defaultSessionConfiguration;
        configuration.URLCache = [[NSURLCache alloc] initWithMemoryCapacity:kURLCacheMemoryCapacity
                                                              diskCapacity:kURLCacheDiskCapacity
                                                              directoryURL:nil];
        // What the server says. Podlive's own storage gives its covers a year of freshness, so a second
        // launch asks nothing there. A changed cover is noticed all the same, because the backend stores
        // every new cover under a new address. A feed's cover is kept for as long as its host allows.
        configuration.requestCachePolicy = NSURLRequestUseProtocolCachePolicy;

        _session = [NSURLSession sessionWithConfiguration:configuration];
    });

    return _session;
}

+ (BOOL)answerFromMemoryForKey:(NSString *)imageKey placeholderImage:(NSImage *)placeholderImage prefetchHandler:(LWImageAsyncPrefetchHandler)prefetchHandler {
    let memoryImage = [LWImageCache.sharedInstance cachedImageInMemoryForKey:imageKey];

    dispatch_async(dispatch_get_main_queue(), ^{
        prefetchHandler(memoryImage ?: placeholderImage);
    });

    return (memoryImage != nil);
}

+ (void)fetchImageAtURL:(NSURL *)imageURL keepingItUnder:(NSString *)imageKey completion:(LWImageFetchCompletion)completion {
    let request = [NSURLRequest requestWithURL:imageURL];

    // Whether this came off the disk or the network is what the caller is told, and the session knows:
    // a response it answered from its own cache is already stored for this request.
    let wasCached = ([NSImage.coverSession.configuration.URLCache cachedResponseForRequest:request] != nil);

    let task = [NSImage.coverSession dataTaskWithRequest:request
                                       completionHandler:^(NSData *data, NSURLResponse *response, NSError *error) {
        let imageCache = LWImageCache.sharedInstance;
        let image = [imageCache imageFromData:data];
        if (image) {
            [imageCache keepImage:image forKey:imageKey];
        }

        completion(image, wasCached);
    }];
    [task resume];
}

@end


// MARK: - LWImageCache

@interface LWImageCache ()
@property (nonatomic, strong) NSCache<NSString *, NSImage *> *memoryCache;
@end

@implementation LWImageCache

LW_SINGLETON(sharedInstance)

- (instancetype)initSingleton {
    self = [super init];
    if (!self) return nil;

    _memoryCache = NSCache.new;
    _memoryCache.totalCostLimit = kMemoryCacheCostLimit;

    return self;
}

// MARK: - API

- (NSImage *_Nullable)cachedImageInMemoryForKey:(NSString *_Nonnull)imageKey {
    NSParameterAssert(imageKey != nil);
    return [self.memoryCache objectForKey:imageKey];
}

// MARK: - Private

// Costed by the pixels it holds rather than by the bytes it arrived as. A feed's cover usually arrives at
// 1400 pixels across or more and is kept at no more than kLargestDrawnCoverInPixels, so costed by its file
// a handful of covers would fill a cache that holds dozens of decoded ones.
- (void)keepImage:(NSImage *)image forKey:(NSString *)imageKey {
    if (!image || imageKey.length == 0) {
        return;
    }

    let decoded = [image CGImageForProposedRect:NULL context:nil hints:nil];
    let decodedBytes = CGImageGetBytesPerRow(decoded) * CGImageGetHeight(decoded);

    [self.memoryCache setObject:image forKey:imageKey cost:decodedBytes];
}

/**
 A cover brought down to the size it is drawn at, decoded once.

 Read through ImageIO rather than handed to NSImage whole. A cover arrives at whatever size it was
 uploaded at, often a megabyte and two thousand pixels across, and every one of those pixels would be
 decoded and held for a picture drawn at a fraction of it.

 @param data The bytes as they came off the network or out of the cache.
 @return The image at no more than the size it is ever drawn at, or nil where the bytes are not an image.
 */
- (NSImage *_Nullable)imageFromData:(NSData *)data {
    if (data.length == 0) {
        return nil;
    }

    let source = CGImageSourceCreateWithData((__bridge CFDataRef)data, (__bridge CFDictionaryRef)@{
        (id)kCGImageSourceShouldCache: @NO,
    });

    if (!source) {
        return nil;
    }

    let thumbnail = CGImageSourceCreateThumbnailAtIndex(source, 0, (__bridge CFDictionaryRef)@{
        (id)kCGImageSourceCreateThumbnailFromImageAlways: @YES,
        (id)kCGImageSourceCreateThumbnailWithTransform: @YES,
        (id)kCGImageSourceShouldCacheImmediately: @YES,
        (id)kCGImageSourceThumbnailMaxPixelSize: @(kLargestDrawnCoverInPixels),
    });

    CFRelease(source);

    if (!thumbnail) {
        return nil;
    }

    let image = [[NSImage alloc] initWithCGImage:thumbnail size:NSZeroSize];
    CGImageRelease(thumbnail);

    return image;
}

@end
