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

+ (NSImage *)_imageWithName:(NSString *)imageName size:(NSSize)imageSize tintColor:(NSColor *)tintColor {
    NSImage *_image = [NSImage imageNamed:imageName sizedTo:imageSize];

    if (tintColor) {
        _image = [_image imageTintedWithColor:tintColor];
    }

    return _image;
}

@end
