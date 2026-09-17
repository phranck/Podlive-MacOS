//
//  Created by Frank Gregor on 05.01.15.
//  Copyright (c) 2015 cocoa:naut. All rights reserved.
//

@interface NSView (Podlive)

// MARK: - Managing Views
// -hasSubView: and -bringSubViewToFront: live in the NSView (CCNNavigationController) category,
// which is the only thing that uses them. Declaring them here as well would put two implementations
// of the same selector on NSView and leave it to the linker which one runs.
- (void)addVibrancyBlendingMode:(NSVisualEffectBlendingMode)mode;

/**
 A view that frosts whatever is behind it inside the window.

 The player and the title bar both float over the grid and both frost it, so the material and the
 blending are decided here rather than once in each of them.

 The frosting stays on whilst the window is not the active one, because neither of the two should look
 switched off whilst a podcast is playing.

 @return The view, laid out by constraints and carrying none of its own yet.
 */
+ (NSVisualEffectView *_Nonnull)frostedBackgroundView;

@property (nullable, nonatomic, strong) NSColor *backgroundColor;

@end
