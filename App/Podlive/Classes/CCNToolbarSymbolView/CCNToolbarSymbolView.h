//
//  Created by Frank Gregor on 18/09/2026.
//  Copyright © 2026 cocoa:naut. All rights reserved.
//

NS_ASSUME_NONNULL_BEGIN

/**
 A symbol in the window's title bar, drawn so that it stays legible whether the window is in front or not.

 Whilst the window is the active one the symbol is drawn hierarchically, which gives a mark its depth.
 Whilst it is not, it is drawn in one colour. The reason is what a toolbar does to its contents when
 the window goes behind another: it holds them all back, and the faint layers of a hierarchical symbol
 go below what a screen can show. Measured on macOS 27 with an inactive window, a hierarchical mark on
 the secondary label colour left nothing but its badge, whilst the same mark in one colour stayed whole.

 The view rebuilds its symbol whenever the window changes hands or the appearance changes, so callers
 hand over the name and the colour once.
 */
@interface CCNToolbarSymbolView : NSImageView

/**
 @param symbolName  The SF Symbol to draw.
 @param inkHeight   How tall the mark is to stand, in points. The mark, not the picture around it.
 @param color       The colour it is shaded from.
 @param description What it shows, read out by VoiceOver.
 */
+ (instancetype)symbolViewNamed:(NSString *)symbolName
                      inkHeight:(CGFloat)inkHeight
                          color:(NSColor *)color
                    description:(nullable NSString *)description;

@property (nonatomic, copy) NSString *symbolName;
@property (nonatomic, strong) NSColor *color;
@property (nonatomic, assign) CGFloat inkHeight;

@end

NS_ASSUME_NONNULL_END
