//
//  Created by Frank Gregor on 28/02/2017.
//  Copyright © 2017 cocoa:naut. All rights reserved.
//

@interface CCNChannelGridViewController : NSViewController

@property (nonatomic, readonly) NSScrollView *scrollView;

/**
 Keeps `inset` points free above the grid, on top of the space the title bar already takes.

 The grid is moved by its own top constraint rather than by the scroll view's content insets, because
 NSScrollView offers no animation for those and would put the content in its new place in one jump.

 @param inset    How much room to leave, in points. The search bar asks for its own height.
 @param animated Pass YES from inside an NSAnimationContext group and the grid slides in step with
                 whatever is claiming the space. Pass NO to move it at once.
 */
- (void)setAdditionalTopInset:(CGFloat)inset animated:(BOOL)animated;

@end
