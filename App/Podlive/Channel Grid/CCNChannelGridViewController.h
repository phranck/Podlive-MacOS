//
//  Created by Frank Gregor on 28/02/2017.
//  Copyright © 2017 cocoa:naut. All rights reserved.
//

@interface CCNChannelGridViewController : NSViewController

@property (nonatomic, readonly) NSScrollView *scrollView;

/**
 Leaves `inset` points of room at the top, on top of what the title bar already takes.

 The grid itself fills the window, so the podcasts pass behind the title bar and give it something to
 frost. What changes is only how far the first row can be scrolled clear of whatever sits above it.

 @param inset How much room to leave, in points. The search bar asks for its own height.
 */
- (void)setAdditionalTopInset:(CGFloat)inset;

/**
 Leaves `inset` points of room to scroll past the bottom of the grid, where the player floats.

 The grid itself keeps its full height, so the player sits over it and the podcasts pass behind it.
 What changes is only how far the last row can be scrolled clear of it.

 There is no animated variant, because this is the scroll view's own content inset and NSScrollView
 offers no animation for it. Nothing moves on screen when it changes, so nothing needs one.

 @param inset How much room to leave, in points.
 */
- (void)setAdditionalBottomInset:(CGFloat)inset;

/**
 Collapses the expanded channel detail view and deselects its item.

 @return YES when a detail view was open and is now closing. A caller handling Escape uses this to tell
         whether the key was spent here or still belongs to whatever else is open.
 */
- (BOOL)collapseOpenDetailView;

@end
