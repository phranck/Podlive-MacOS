//
//  Created by Frank Gregor on 11/03/2017.
//  Copyright © 2017 cocoa:naut. All rights reserved.
//

NS_ASSUME_NONNULL_BEGIN

@interface NSImage (Podlive)

+ (NSImage *)applicationIcon;
+ (NSImage *)alertSignInfo;
+ (NSImage *)alertSignError;
+ (NSImage *)anonymousAvatarWithSize:(NSSize)imageSize;
+ (NSImage *)channelPlaceholder;

/**
 A system symbol, drawn hierarchically.

 Every symbol Podlive shows in a toolbar comes through here, so the size and the way they are drawn are
 decided once rather than at each of the places that shows one.

 @param symbolName  The SF Symbol name.
 @param pointSize   How large to draw it.
 @param description What the symbol shows, read out by VoiceOver.
 @return The symbol, or nil when this system carries no symbol under that name.
 */
+ (nullable NSImage *)hierarchicalSymbolNamed:(NSString *)symbolName
                                    pointSize:(CGFloat)pointSize
                                  description:(NSString *)description;

/**
 A system symbol drawn in more than one colour.

 The colours are handed to the symbol's layers in order, so a symbol of two layers takes the first two.

 @param symbolName    The SF Symbol name.
 @param pointSize     How large to draw it.
 @param paletteColors One colour per layer, outermost first.
 @param description   What the symbol shows, read out by VoiceOver.
 @return The symbol, or nil when this system carries no symbol under that name.
 */
+ (nullable NSImage *)paletteSymbolNamed:(NSString *)symbolName
                               pointSize:(CGFloat)pointSize
                           paletteColors:(NSArray<NSColor *> *)paletteColors
                             description:(NSString *)description;

@end

NS_ASSUME_NONNULL_END
