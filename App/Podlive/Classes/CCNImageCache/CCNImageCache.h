//
//  Created by Frank Gregor on 24/02/2017.
//  Copyright © 2017 cocoa:naut. All rights reserved.
//


typedef void (^CCNImageAsyncPrefetchHandler)(__weak NSImage *_Nullable cachedImage);
typedef void (^CCNImageAsyncLoadCompletion)(NSImage *_Nullable fetchedImage, BOOL isCached);


// MARK: - NSImage+AsyncLoading
@interface NSImage (AsyncLoading)
+ (void)loadFromURL:(NSURL *_Nonnull)imageURL placeholderImage:(NSImage *_Nonnull)placeholderImage prefetchHandler:(nonnull CCNImageAsyncPrefetchHandler)prefetchHandler fetchCompletion:(nonnull CCNImageAsyncLoadCompletion)fetchCompletion;
+ (void)cacheImageInBackgroundWithURL:(NSURL *_Nonnull)imageURL;
@end

// MARK: - CCNImageCache

/**
 A two-tier cache for the cover art the grid and the player show.

 Images live in memory for as long as the system allows and on disk until they age out. The disk copy
 holds the bytes exactly as they were downloaded, so nothing is re-encoded on the way in or out.
 */
@interface CCNImageCache : NSObject

+ (nonnull instancetype)sharedInstance;

/** The serial queue every disk access runs on. */
@property (nonatomic, readonly) dispatch_queue_t _Nonnull cacheQueue;

/**
 Stores `imageData` under `imageKey` in both tiers.

 The bytes go to disk as they arrived, and the decoded image goes into memory at once, because the
 caller has just decoded it anyway.

 @param imageData The downloaded bytes. Empty data is ignored.
 @param imageKey  Usually the absolute URL the image came from.
 */
- (void)cacheImageData:(NSData *_Nonnull)imageData forKey:(NSString *_Nonnull)imageKey;

/**
 The image for `imageKey` from memory only.

 Cheap enough for the main thread, which is what makes it the right first question whilst the grid is
 scrolling.

 @param imageKey The key the image was stored under.
 @return The image, or nil when it is not in memory.
 */
- (NSImage *_Nullable)cachedImageInMemoryForKey:(NSString *_Nonnull)imageKey;

/**
 The image for `imageKey` from memory, falling back to the disk copy.

 Reads and decodes from disk on a miss, so call it from `cacheQueue` rather than the main thread. A
 disk hit is promoted into memory on the way out.

 @param imageKey The key the image was stored under.
 @return The image, or nil when neither tier holds it.
 */
- (NSImage *_Nullable)cachedImageForKey:(NSString *_Nonnull)imageKey;

@end
