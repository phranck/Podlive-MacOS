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
 What the grid, the player and the menu bar panel draw their covers from.

 Two tiers, and only one of them is ours. The bytes are kept by the system's own HTTP cache, which knows
 what the server said about them and asks again only when it has to. What this class holds is the
 expensive half: images already decoded, and decoded no larger than they are ever drawn.
 */
@interface CCNImageCache : NSObject

+ (nonnull instancetype)sharedInstance;

/**
 A cover already decoded, or nothing.

 Asked before anything is fetched, so a cover scrolling back into view is drawn from what is already
 there rather than fetched again.

 @param imageKey The image's URL as a string.
 @return The image, or nil where it is not in memory.
 */
- (NSImage *_Nullable)cachedImageInMemoryForKey:(NSString *_Nonnull)imageKey;

@end
