//
//  Created by Frank Gregor on 24/02/2017.
//  Copyright © 2017 cocoa:naut. All rights reserved.
//

#import "CCNImageCache.h"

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


// What the category below reaches for. Private to this file, because nothing outside it decodes or
// keeps an image.
@interface CCNImageCache (Private)
- (NSImage *_Nullable)imageFromData:(NSData *)data;
- (void)keepImage:(NSImage *)image forKey:(NSString *)imageKey costingBytes:(NSUInteger)bytes;
@end


// MARK: - NSImage+AsyncLoading

@implementation NSImage (AsyncLoading)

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
        // What the server says, which for these covers is a year of freshness plus an ETag, so a second
        // launch asks nothing and a changed cover is noticed all the same.
        configuration.requestCachePolicy = NSURLRequestUseProtocolCachePolicy;

        _session = [NSURLSession sessionWithConfiguration:configuration];
    });

    return _session;
}

+ (void)loadFromURL:(NSURL *_Nonnull)imageURL placeholderImage:(NSImage *_Nonnull)placeholderImage prefetchHandler:(nonnull CCNImageAsyncPrefetchHandler)prefetchHandler fetchCompletion:(nonnull CCNImageAsyncLoadCompletion)fetchCompletion {
    NSParameterAssert(imageURL != nil);

    let imageCache = CCNImageCache.sharedInstance;
    let imageKey = imageURL.absoluteString;

    // An image already decoded goes straight to the caller, so a cover scrolling back into view is there
    // rather than the placeholder.
    let memoryImage = [imageCache cachedImageInMemoryForKey:imageKey];
    dispatch_async(dispatch_get_main_queue(), ^{
        prefetchHandler(memoryImage ?: placeholderImage);
    });

    if (memoryImage) {
        return;
    }

    let request = [NSURLRequest requestWithURL:imageURL];

    // Whether this came off the disk or the network is what the caller is told, and the session knows:
    // a response it answered from its own cache is already stored for this request.
    let wasCached = ([NSImage.coverSession.configuration.URLCache cachedResponseForRequest:request] != nil);

    let task = [NSImage.coverSession dataTaskWithRequest:request
                                       completionHandler:^(NSData *data, NSURLResponse *response, NSError *error) {
        let image = [imageCache imageFromData:data];
        if (!image) {
            return;
        }

        [imageCache keepImage:image forKey:imageKey costingBytes:data.length];

        dispatch_async(dispatch_get_main_queue(), ^{
            fetchCompletion(image, wasCached);
        });
    }];
    [task resume];
}

+ (void)cacheImageInBackgroundWithURL:(NSURL *_Nonnull)imageURL {
    NSParameterAssert(imageURL != nil);

    let imageCache = CCNImageCache.sharedInstance;
    let imageKey = imageURL.absoluteString;

    if ([imageCache cachedImageInMemoryForKey:imageKey]) {
        return;
    }

    let task = [NSImage.coverSession dataTaskWithRequest:[NSURLRequest requestWithURL:imageURL]
                                       completionHandler:^(NSData *data, NSURLResponse *response, NSError *error) {
        let image = [imageCache imageFromData:data];
        if (image) {
            [imageCache keepImage:image forKey:imageKey costingBytes:data.length];
        }
    }];
    [task resume];
}

@end


// MARK: - CCNImageCache

@interface CCNImageCache ()
@property (nonatomic, strong) NSCache<NSString *, NSImage *> *memoryCache;
@end

@implementation CCNImageCache

CCN_SINGLETON(sharedInstance)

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

- (void)keepImage:(NSImage *)image forKey:(NSString *)imageKey costingBytes:(NSUInteger)bytes {
    if (!image || imageKey.length == 0) {
        return;
    }

    [self.memoryCache setObject:image forKey:imageKey cost:bytes];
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
