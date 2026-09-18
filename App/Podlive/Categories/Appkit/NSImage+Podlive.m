//
//  Created by Frank Gregor on 11/03/2017.
//  Copyright © 2017 cocoa:naut. All rights reserved.
//

#import "NSImage+Podlive.h"
#import "NSImage+Tools.h"
#import "NSColor+Podlive.h"

@implementation NSImage (Podlive)

+ (NSImage *)applicationIcon {
    static dispatch_once_t onceToken;
    static NSImage *_image = nil;
    dispatch_once(&onceToken, ^{
        _image = [NSImage imageNamed:@"app-icon"];
    });
    return _image;
}

+ (NSImage *)alertSignInfo {
    return [self _imageWithName:@"alert-ino" size:NSMakeSize(64.0, 64.0) tintColor:nil];
}

+ (NSImage *)alertSignError {
    return [self _imageWithName:@"alert-error" size:NSMakeSize(64.0, 64.0) tintColor:nil];
}

+ (NSImage *)anonymousAvatarWithSize:(NSSize)imageSize {
    return [self _imageWithName:@"anon-avatar" size:imageSize tintColor:NSColor.lightGrayColor];
}

+ (NSImage *)channelPlaceholder {
    return [self _imageWithName:@"channel-placeholder" size:NSMakeSize(256.0, 256.0) tintColor:NSColor.lightGrayColor];
}

+ (NSImage *)hierarchicalSymbolNamed:(NSString *)symbolName pointSize:(CGFloat)pointSize description:(NSString *)description {
    let symbol = [NSImage imageWithSystemSymbolName:symbolName accessibilityDescription:description];
    if (!symbol) {
        CCNLogError(@"no SF Symbol named '%@' on this system", symbolName);
        return nil;
    }

    let sizeConfiguration = [NSImageSymbolConfiguration configurationWithPointSize:pointSize weight:NSFontWeightRegular];
    let configuration = [sizeConfiguration configurationByApplyingConfiguration:NSImageSymbolConfiguration.configurationPreferringHierarchical];

    return [symbol imageWithSymbolConfiguration:configuration] ?: symbol;
}

- (NSRect)inkBounds {
    let representation = [[NSBitmapImageRep alloc] initWithBitmapDataPlanes:NULL
                                                                 pixelsWide:(NSInteger)ceil(self.size.width)
                                                                 pixelsHigh:(NSInteger)ceil(self.size.height)
                                                              bitsPerSample:8
                                                            samplesPerPixel:4
                                                                   hasAlpha:YES
                                                                   isPlanar:NO
                                                             colorSpaceName:NSDeviceRGBColorSpace
                                                                bytesPerRow:0
                                                               bitsPerPixel:0];
    if (!representation) {
        return NSMakeRect(0.0, 0.0, self.size.width, self.size.height);
    }

    [NSGraphicsContext saveGraphicsState];
    NSGraphicsContext.currentContext = [NSGraphicsContext graphicsContextWithBitmapImageRep:representation];
    [self drawInRect:NSMakeRect(0.0, 0.0, self.size.width, self.size.height)];
    [NSGraphicsContext restoreGraphicsState];

    NSInteger left = representation.pixelsWide, right = -1, top = representation.pixelsHigh, bottom = -1;
    for (NSInteger row = 0; row < representation.pixelsHigh; row++) {
        for (NSInteger column = 0; column < representation.pixelsWide; column++) {
            if ([representation colorAtX:column y:row].alphaComponent <= 0.02) {
                continue;
            }

            if (column < left)  left = column;
            if (column > right) right = column;
            if (row < top)      top = row;
            if (row > bottom)   bottom = row;
        }
    }

    if (right < 0) {
        return NSMakeRect(0.0, 0.0, self.size.width, self.size.height);
    }

    // A bitmap counts its rows from the top and an image its coordinates from the bottom.
    return NSMakeRect(left,
                      representation.pixelsHigh - bottom - 1,
                      right - left + 1,
                      bottom - top + 1);
}

// The size and the colour have to be applied together. Handing a symbol a colour configuration on its
// own replaces everything it was configured with, and it falls back to the default size.
// Close enough that no screen can show the difference, which is half a pixel at two times.
static const CGFloat kInkHeightTolerance = 0.25;

// Three is what the worst of them needs. A symbol's mark does not grow quite in step with its point
// size, because the family redraws itself at certain sizes, so one correction overshoots and the next
// closes most of what is left.
static const NSUInteger kInkHeightPasses = 3;

+ (NSImage *)monochromeSymbolNamed:(NSString *)symbolName inkHeight:(CGFloat)inkHeight color:(NSColor *)color description:(NSString *)description {
    // A palette of one colour is how a symbol is asked for in a single weight throughout.
    let symbol = [NSImage imageWithSystemSymbolName:symbolName accessibilityDescription:description];
    if (!symbol) {
        CCNLogError(@"no SF Symbol named '%@' on this system", symbolName);
        return nil;
    }

    NSImage *(^build)(CGFloat) = ^NSImage *(CGFloat pointSize) {
        let sizeConfiguration = [NSImageSymbolConfiguration configurationWithPointSize:pointSize weight:NSFontWeightRegular];
        let configuration = [sizeConfiguration configurationByApplyingConfiguration:
                             [NSImageSymbolConfiguration configurationWithPaletteColors:@[ color ]]];

        return [symbol imageWithSymbolConfiguration:configuration] ?: symbol;
    };

    var pointSize = inkHeight;
    var drawn = build(pointSize);
    for (NSUInteger pass = 0; pass < kInkHeightPasses; pass++) {
        let measured = NSHeight(drawn.inkBounds);
        if (measured <= 0.0 || fabs(measured - inkHeight) < kInkHeightTolerance) {
            break;
        }

        pointSize = pointSize * inkHeight / measured;
        drawn = build(pointSize);
    }

    return drawn;
}

+ (NSImage *)hierarchicalSymbolNamed:(NSString *)symbolName inkHeight:(CGFloat)inkHeight color:(NSColor *)color description:(NSString *)description {
    // Asked for at the height as though it were the point size, then measured and asked for again at
    // the point size that height actually takes.
    var pointSize = inkHeight;
    var symbol = [self hierarchicalSymbolNamed:symbolName pointSize:pointSize color:color description:description];

    for (NSUInteger pass = 0; pass < kInkHeightPasses; pass++) {
        let measured = NSHeight(symbol.inkBounds);
        if (measured <= 0.0 || fabs(measured - inkHeight) < kInkHeightTolerance) {
            break;
        }

        pointSize = pointSize * inkHeight / measured;
        symbol = [self hierarchicalSymbolNamed:symbolName pointSize:pointSize color:color description:description];
    }

    return symbol;
}

+ (NSImage *)hierarchicalSymbolNamed:(NSString *)symbolName pointSize:(CGFloat)pointSize color:(NSColor *)color description:(NSString *)description {
    let symbol = [NSImage imageWithSystemSymbolName:symbolName accessibilityDescription:description];
    if (!symbol) {
        CCNLogError(@"no SF Symbol named '%@' on this system", symbolName);
        return nil;
    }

    let sizeConfiguration = [NSImageSymbolConfiguration configurationWithPointSize:pointSize weight:NSFontWeightRegular];
    let configuration = [sizeConfiguration configurationByApplyingConfiguration:
                         [NSImageSymbolConfiguration configurationWithHierarchicalColor:color]];

    return [symbol imageWithSymbolConfiguration:configuration] ?: symbol;
}

+ (NSImage *)paletteSymbolNamed:(NSString *)symbolName pointSize:(CGFloat)pointSize paletteColors:(NSArray<NSColor *> *)paletteColors description:(NSString *)description {
    let symbol = [NSImage imageWithSystemSymbolName:symbolName accessibilityDescription:description];
    if (!symbol) {
        CCNLogError(@"no SF Symbol named '%@' on this system", symbolName);
        return nil;
    }

    let sizeConfiguration = [NSImageSymbolConfiguration configurationWithPointSize:pointSize weight:NSFontWeightRegular];
    let configuration = [sizeConfiguration configurationByApplyingConfiguration:[NSImageSymbolConfiguration configurationWithPaletteColors:paletteColors]];

    return [symbol imageWithSymbolConfiguration:configuration] ?: symbol;
}

+ (NSImage *)outlinedSymbolNamed:(NSString *)symbolName pointSize:(CGFloat)pointSize fillColors:(NSArray<NSColor *> *)fillColors outlineColor:(NSColor *)outlineColor outlineWidth:(CGFloat)outlineWidth description:(NSString *)description {
    let filled = [self paletteSymbolNamed:symbolName pointSize:pointSize paletteColors:fillColors description:description];
    let outline = [self paletteSymbolNamed:symbolName pointSize:pointSize paletteColors:@[ outlineColor ] description:description];
    if (!filled || !outline) {
        return nil;
    }

    // The rim is the symbol itself, drawn in the outline colour once for each direction it has to
    // spread into, with the filled symbol laid over the top. Eight directions is what stops the
    // corners of the rim from being thinner than its sides.
    let offsets = @[
        @(0), @(45), @(90), @(135), @(180), @(225), @(270), @(315)
    ];

    let canvasSize = NSMakeSize(filled.size.width + (2 * outlineWidth), filled.size.height + (2 * outlineWidth));

    return [NSImage imageWithSize:canvasSize flipped:NO drawingHandler:^BOOL(NSRect dstRect) {
        let centredRect = NSMakeRect(outlineWidth, outlineWidth, filled.size.width, filled.size.height);

        for (NSNumber *theAngle in offsets) {
            let radians = theAngle.doubleValue * M_PI / 180.0;
            let offsetRect = NSOffsetRect(centredRect, cos(radians) * outlineWidth, sin(radians) * outlineWidth);
            [outline drawInRect:offsetRect];
        }

        [filled drawInRect:centredRect];

        return YES;
    }];
}

// Two fill colours, because the symbol is a thumb inside a filled circle: the thumb takes the first and
// the circle the second. One colour would paint both and the thumb would vanish into the circle.
//
// The rim is what keeps the mark legible, because it sits on cover art of any colour.
+ (NSImage *)subscriptionSymbolNamed:(NSString *)symbolName pointSize:(CGFloat)pointSize description:(NSString *)description {
    return [self outlinedSymbolNamed:symbolName
                           pointSize:pointSize
                          fillColors:@[ NSColor.whiteColor, NSColor.subscriptionColor ]
                        outlineColor:NSColor.whiteColor
                        outlineWidth:kCCNSubscribeOutlineWidth
                         description:description];
}

+ (NSImage *)_imageWithName:(NSString *)imageName size:(NSSize)imageSize tintColor:(NSColor *)tintColor {
    NSImage *_image = [NSImage imageNamed:imageName sizedTo:imageSize];

    if (tintColor) {
        _image = [_image imageTintedWithColor:tintColor];
    }

    return _image;
}

@end
