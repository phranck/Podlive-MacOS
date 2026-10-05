//
//  LWImageCacheTests.m
//  How many decoded covers stay in memory.
//
//  Copyright © 2026 LAYERED. All rights reserved.
//

#import <XCTest/XCTest.h>

#import "LWPrivateInterfaces.h"

/**
 The decoded covers against the grid they are drawn in.

 A cover that falls out of memory is not lost, only decoded again, and until it is the grid shows the
 placeholder and fades the cover in a second time. Nothing fails; the grid just flickers whenever
 somebody scrolls back, which is how the limit being too small was found.
 */
@interface LWImageCacheTests : XCTestCase
@end

@implementation LWImageCacheTests

/// The grid on staging on 2026-10-06: 104 covers from a feed and 41 originals loaded for their
/// transparency, all decoded at the largest size a cover is drawn at.
static const NSUInteger kFullSizeCovers = 145;

/// The rest of the 472 podcasts, shown with the backend's thumbnail.
static const NSUInteger kThumbnailCovers = 327;

/// What `LWImageCache.m` decodes a large cover down to.
static const size_t kFullSizeEdge = 512;

/// What the backend makes its thumbnails at.
static const size_t kThumbnailEdge = 200;

- (void)testEveryCoverTheGridShowsStaysInMemory {
    let cache = LWImageCache.sharedInstance;
    let run = NSUUID.UUID.UUIDString;
    NSMutableArray<NSString *> *keys = NSMutableArray.new;

    for (NSUInteger index = 0; index < kFullSizeCovers + kThumbnailCovers; index++) {
        let key = [NSString stringWithFormat:@"test %@ %lu", run, (unsigned long)index];
        let edge = (index < kFullSizeCovers ? kFullSizeEdge : kThumbnailEdge);
        [cache keepImage:[self coverWithEdge:edge] forKey:key];
        [keys addObject:key];
    }

    NSUInteger kept = 0;
    for (NSString *key in keys) {
        if ([cache cachedImageInMemoryForKey:key]) {
            kept++;
        }
    }

    XCTAssertEqual(kept, keys.count, @"scrolling back to the covers that fell out shows the placeholder");
}

// MARK: - Helpers

/// A square cover as ImageIO decodes one: opaque, eight bits a channel.
- (NSImage *)coverWithEdge:(size_t)edge {
    let space = CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
    let context = CGBitmapContextCreate(NULL, edge, edge, 8, 0, space, (CGBitmapInfo)kCGImageAlphaNoneSkipLast);
    let decoded = CGBitmapContextCreateImage(context);
    let cover = [[NSImage alloc] initWithCGImage:decoded size:NSZeroSize];

    CGImageRelease(decoded);
    CGContextRelease(context);
    CGColorSpaceRelease(space);

    return cover;
}

@end
