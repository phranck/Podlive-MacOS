//
//  Created by Frank Gregor on 21/05/2017.
//  Copyright © 2017 cocoa:naut. All rights reserved.
//

#import "NSWindow+Podlive.h"
#import "NSAppearance+Podlive.h"
#import "NSApplication+Tools.h"
#import "CCNConstants.h"

@implementation NSWindow (Podlive)

+ (instancetype)mainWindowWithContentViewController:(__kindof NSViewController *)contentViewController {
    let windowMinFrame = NSMakeRect(0, 0, 692.0, 360.0);
    let windowInitialFrame = NSMakeRect(0, 0, 880.0, 700.0);

    let styleMask = (NSWindowStyleMaskTitled | NSWindowStyleMaskFullSizeContentView | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable | NSWindowStyleMaskResizable);

    let _window = [[NSWindow alloc] initWithContentRect:windowInitialFrame styleMask:styleMask backing:NSBackingStoreBuffered defer:NO];
    _window.minSize               = windowMinFrame.size;
    _window.maxSize               = NSMakeSize(CGFLOAT_MAX, CGFLOAT_MAX);
    _window.contentViewController = contentViewController;
    _window.delegate              = contentViewController;
    _window.titleVisibility       = NSWindowTitleHidden;

    // The title bar draws no background of its own, so the frosted header in CCNApplicationViewController
    // is what shows there. The system's own material blurs the desktop behind the window rather than the
    // grid inside it, which is a different look from the player.
    _window.titlebarAppearsTransparent = YES;
    _window.tabbingMode           = NSWindowTabbingModeDisallowed;
    _window.showsToolbarButton    = NO;
    _window.releasedWhenClosed    = NO;
    _window.alphaValue            = 0.0;

    // The autosave name is set first so every later move and resize is written back under it.
    // -setFrameUsingName: answers NO when nothing was saved yet, which is the only case that needs
    // the initial frame.
    NSString *windowFrameAutosaveName = [NSString stringWithFormat:@"%@ %@", NSApplication.applicationName , @"Application Window"];
    [_window setFrameAutosaveName:windowFrameAutosaveName];

    if (![_window setFrameUsingName:windowFrameAutosaveName]) {
        [_window setFrame:windowInitialFrame display:YES];
        [_window center];
    }

    let toolbar = [[NSToolbar alloc] initWithIdentifier:@"mainToolBar"];
    toolbar.displayMode = NSToolbarDisplayModeIconOnly;
    toolbar.delegate = contentViewController;
    toolbar.allowsUserCustomization = NO;
    toolbar.centeredItemIdentifiers = [NSSet setWithObject:kCCNChannelFilterIdentifier];

    // The toolbar gets a row of its own. In the unified style it is granted about 36 points, which is
    // not enough for a symbol of this size with its label underneath, and the label is cut off.
    _window.toolbarStyle = NSWindowToolbarStyleExpanded;
    _window.toolbar = toolbar;

    [_window makeKeyAndOrderFront:nil];

    return _window;
}

// -contentRectForFrameRect: answers with the whole frame for a full-size content view and would
// report zero here, so the difference to the layout rect is what gives the real figure.
- (CGFloat)titlebarHeight {
    return NSHeight(self.contentView.bounds) - NSHeight(self.contentLayoutRect);
}

@end
