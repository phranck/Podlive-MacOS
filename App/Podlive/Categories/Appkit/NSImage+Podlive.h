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

/**
 A system symbol with a line drawn round its outline.

 The outline is the symbol's own shape, not a box around it, so a star comes out as a star with a rim.
 That rim is what keeps the symbol readable on artwork of any colour.

 @param symbolName   The SF Symbol name.
 @param pointSize    How large to draw it.
 @param fillColors   One colour per layer of the symbol. A symbol of two layers, such as a glyph inside
                     a filled circle, needs two, or both layers come out the same colour and the glyph
                     disappears into the shape behind it.
 @param outlineColor The colour of the rim.
 @param outlineWidth How thick the rim is, in points.
 @param description  What the symbol shows, read out by VoiceOver.
 @return The symbol, or nil when this system carries no symbol under that name.
 */
+ (nullable NSImage *)outlinedSymbolNamed:(NSString *)symbolName
                                pointSize:(CGFloat)pointSize
                               fillColors:(NSArray<NSColor *> *)fillColors
                             outlineColor:(NSColor *)outlineColor
                             outlineWidth:(CGFloat)outlineWidth
                              description:(NSString *)description;

@end

NS_ASSUME_NONNULL_END
