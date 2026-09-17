//
//  Created by Frank Gregor on 24/02/2017.
//  Copyright © 2017 cocoa:naut. All rights reserved.
//

#import "CCNImageCache.h"
#import "NSString+Tools.h"

// Cover art rarely changes and nothing else ever deletes from the cache directory, so without this
// the folder grows for the life of the installation.
static const NSTimeInterval kDiskCacheMaxAge = 30 * 24 * 60 * 60;

// The memory tier is bounded by the byte cost of the images put into it. macOS empties an NSCache
// under pressure on its own; this only keeps it from growing without limit in the meantime.
static const NSUInteger kMemoryCacheCostLimit = 32 * 1024 * 1024;


// MARK: - NSImage+AsyncLoading

@implementation NSImage (AsyncLoading)

+ (void)loadFromURL:(NSURL *_Nonnull)imageURL placeholderImage:(NSImage *_Nonnull)placeholderImage prefetchHandler:(nonnull CCNImageAsyncPrefetchHandler)prefetchHandler fetchCompletion:(nonnull CCNImageAsyncLoadCompletion)fetchCompletion {
    NSParameterAssert(imageURL != nil);

    let imageCache = CCNImageCache.sharedInstance;
    let imageKey = imageURL.absoluteString;

    // An image already in memory goes straight to the caller, so a cell that scrolls back into view
    // shows its cover art rather than the placeholder.
    let memoryImage = [imageCache cachedImageInMemoryForKey:imageKey];
    dispatch_async(dispatch_get_main_queue(), ^{
        prefetchHandler(memoryImage ?: placeholderImage);
    });

    if (memoryImage) {
        return;
    }

    dispatch_async(imageCache.cacheQueue, ^{
        let diskImage = [imageCache cachedImageForKey:imageKey];
        if (diskImage) {
            dispatch_async(dispatch_get_main_queue(), ^{
                fetchCompletion(diskImage, YES);
            });
            return;
        }

        let task = [NSURLSession.sharedSession dataTaskWithRequest:[NSURLRequest requestWithURL:imageURL]
                                                 completionHandler:^(NSData *data, NSURLResponse *response, NSError *error) {
            let fetchedImage = [[NSImage alloc] initWithData:data];
            if (!fetchedImage) {
                return;
            }

            [imageCache cacheImageData:data forKey:imageKey];
            dispatch_async(dispatch_get_main_queue(), ^{
                fetchCompletion(fetchedImage, NO);
            });
        }];
        [task resume];
    });
}

+ (void)cacheImageInBackgroundWithURL:(NSURL *_Nonnull)imageURL {
    NSParameterAssert(imageURL != nil);

    let imageCache = CCNImageCache.sharedInstance;
    let imageKey = imageURL.absoluteString;

    dispatch_async(imageCache.cacheQueue, ^{
        if ([imageCache cachedImageForKey:imageKey]) {
            return;
        }

        let task = [NSURLSession.sharedSession dataTaskWithRequest:[NSURLRequest requestWithURL:imageURL]
                                                 completionHandler:^(NSData *data, NSURLResponse *response, NSError *error) {
            if ([[NSImage alloc] initWithData:data]) {
                [imageCache cacheImageData:data forKey:imageKey];
            }
        }];
        [task resume];
    });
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

    [self pruneDiskCache];

    return self;
}

// MARK: - API

- (void)cacheImageData:(NSData *_Nonnull)imageData forKey:(NSString *_Nonnull)imageKey {
    if (imageData.length == 0 || imageKey.length == 0) {
        return;
    }

    let image = [[NSImage alloc] initWithData:imageData];
    if (image) {
        [self.memoryCache setObject:image forKey:imageKey cost:imageData.length];
    }

    dispatch_async(self.cacheQueue, ^{
        [imageData writeToFile:[self cacheFilePathForKey:imageKey] atomically:YES];
    });
}

- (NSImage *_Nullable)cachedImageInMemoryForKey:(NSString *_Nonnull)imageKey {
    NSParameterAssert(imageKey != nil);
    return [self.memoryCache objectForKey:imageKey];
}

- (NSImage *_Nullable)cachedImageForKey:(NSString *_Nonnull)imageKey {
    NSParameterAssert(imageKey != nil);

    let memoryImage = [self.memoryCache objectForKey:imageKey];
    if (memoryImage) {
        return memoryImage;
    }

    let cachedData = [NSData dataWithContentsOfFile:[self cacheFilePathForKey:imageKey]];
    if (!cachedData) {
        return nil;
    }

    let cachedImage = [[NSImage alloc] initWithData:cachedData];
    if (cachedImage) {
        [self.memoryCache setObject:cachedImage forKey:imageKey cost:cachedData.length];
    }

    return cachedImage;
}

// MARK: - Custom Accessors

- (dispatch_queue_t)cacheQueue {
    static dispatch_once_t onceToken;
    static dispatch_queue_t _cacheQueue;
    dispatch_once(&onceToken, ^{
        _cacheQueue = dispatch_queue_create("com.cocoanaut.image-cache.queue", DISPATCH_QUEUE_SERIAL);
    });
    return _cacheQueue;
}

// MARK: - Private Helper

// Runs once at start-up. Anything older than the age limit is fetched again on next use, which costs
// one request and keeps the directory from growing for ever.
- (void)pruneDiskCache {
    dispatch_async(self.cacheQueue, ^{
        let fileManager = NSFileManager.defaultManager;
        let cacheDirectoryURL = [NSURL fileURLWithPath:[self cacheDirectory] isDirectory:YES];
        let cachedFileURLs = [fileManager contentsOfDirectoryAtURL:cacheDirectoryURL
                                       includingPropertiesForKeys:@[ NSURLContentModificationDateKey ]
                                                          options:NSDirectoryEnumerationSkipsHiddenFiles
                                                            error:NULL];

        let expiryDate = [NSDate dateWithTimeIntervalSinceNow:-kDiskCacheMaxAge];
        for (NSURL *cachedFileURL in cachedFileURLs) {
            NSDate *modificationDate = nil;
            if (![cachedFileURL getResourceValue:&modificationDate forKey:NSURLContentModificationDateKey error:NULL]) {
                continue;
            }

            if ([modificationDate compare:expiryDate] == NSOrderedAscending) {
                [fileManager removeItemAtURL:cachedFileURL error:NULL];
            }
        }
    });
}

- (NSString *)cacheFilePathForKey:(NSString *_Nonnull)imageKey {
    NSParameterAssert(imageKey != nil);
    return [[self cacheDirectory] stringByAppendingPathComponent:imageKey.SHA1String];
}

- (NSString *)cacheDirectory {
    static dispatch_once_t onceToken;
    static NSString *_cacheDirectory = nil;
    dispatch_once(&onceToken, ^{
        _cacheDirectory = [NSHomeDirectory() stringByAppendingPathComponent:[NSString stringWithFormat:@"Library/Caches/%@", NSStringFromClass(CCNImageCache.class)]];
        [NSFileManager.defaultManager createDirectoryAtPath:_cacheDirectory withIntermediateDirectories:YES attributes:nil error:NULL];
    });
    return _cacheDirectory;
}

@end
