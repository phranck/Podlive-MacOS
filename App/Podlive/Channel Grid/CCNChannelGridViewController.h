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
 Keeps `inset` points free below the grid, which is where the player bar sits whilst it is out.

 @param inset    How much room to leave, in points.
 @param animated As for -setAdditionalTopInset:animated:.
 */
- (void)setAdditionalBottomInset:(CGFloat)inset animated:(BOOL)animated;

/**
 Collapses the expanded channel detail view and deselects its item.

 @return YES when a detail view was open and is now closing. A caller handling Escape uses this to tell
         whether the key was spent here or still belongs to whatever else is open.
 */
- (BOOL)collapseOpenDetailView;

@end
