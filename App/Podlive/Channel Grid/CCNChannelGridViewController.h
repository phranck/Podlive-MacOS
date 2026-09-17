//
//  Created by Frank Gregor on 28/02/2017.
//  Copyright © 2017 cocoa:naut. All rights reserved.
//

@interface CCNChannelGridViewController : NSViewController

@property (nonatomic, readonly) NSScrollView *scrollView;

/**
 Keeps `inset` points free above the grid, on top of the space the title bar already takes.

 The grid is moved by its own edge constraints rather than by the scroll view's content insets,
 because NSScrollView offers no animation for those and would put the content in its new place in one
 jump whilst whatever claimed the space was still sliding.

 @param inset    How much room to leave, in points. The search bar asks for its own height.
 @param animated Pass YES from inside an NSAnimationContext group and the grid slides in step with
                 whatever is claiming the space. Pass NO to move it at once.
 */
- (void)setAdditionalTopInset:(CGFloat)inset animated:(BOOL)animated;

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
