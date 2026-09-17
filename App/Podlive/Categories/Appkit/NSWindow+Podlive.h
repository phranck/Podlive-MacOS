//
//  Created by Frank Gregor on 21/05/2017.
//  Copyright © 2017 cocoa:naut. All rights reserved.
//

@interface NSWindow (Podlive)

+ (instancetype)mainWindowWithContentViewController:(__kindof NSViewController *)contentViewController;

/**
 How much of the content view the title bar and the toolbar cover at the top.

 The main window carries NSWindowStyleMaskFullSizeContentView, so its content view reaches up behind
 both and anything that should stay clear of them has to subtract this itself. The figure depends on
 the toolbar and on the system version, so it is read from the window rather than written down.

 @return The height of the covered band, or zero for a window whose content starts below the title bar.
 */
@property (nonatomic, readonly) CGFloat titlebarHeight;

@end
