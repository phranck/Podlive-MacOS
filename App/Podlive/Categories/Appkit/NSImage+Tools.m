//
//  Created by Frank Gregor on 05.01.15.
//  Copyright (c) 2015 cocoa:naut. All rights reserved.
//

#import "NSImage+Tools.h"

@implementation NSImage (Tools)

- (NSImage *_Nonnull)imageTintedWithColor:(NSColor *_Nullable)inColor  {
    if (!inColor) return self;

    NSImage *tintedImage = [self copy];
    NSSize iconSize = [tintedImage size];
    NSRect iconRect = {NSZeroPoint, iconSize};

    [tintedImage lockFocus];
    [inColor set];
    NSRectFillUsingOperation(iconRect, NSCompositingOperationSourceAtop);
    [tintedImage unlockFocus];

    return tintedImage;
}

@end
