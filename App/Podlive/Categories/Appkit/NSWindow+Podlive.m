//
//  Created by Frank Gregor on 21/05/2017.
//  Copyright © 2017 cocoa:naut. All rights reserved.
//

#import "NSWindow+Podlive.h"
#import "CCNChannelGridFlowLayout.h"
#import "NSAppearance+Podlive.h"
#import "NSApplication+Tools.h"
#import "CCNConstants.h"

@implementation NSWindow (Podlive)

+ (instancetype)mainWindowWithContentViewController:(__kindof NSViewController *)contentViewController {
    // The window is bounded by the grid rather than by round numbers: it never gets narrower than four
    // podcasts across and never wider than seven, because past that the row stops reading as a row and
    // the covers sit in a field of their own. The player keeps its own width inside that range and
    // stands in the middle, which CCNApplicationViewController sees to.
    let windowMinFrame = NSMakeRect(0, 0, CCNGridWindowWidthForColumns(4), 360.0);
    let windowInitialFrame = NSMakeRect(0, 0, CCNGridWindowWidthForColumns(5), 700.0);

    let styleMask = (NSWindowStyleMaskTitled | NSWindowStyleMaskFullSizeContentView | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable | NSWindowStyleMaskResizable);

    let _window = [[NSWindow alloc] initWithContentRect:windowInitialFrame styleMask:styleMask backing:NSBackingStoreBuffered defer:NO];
    _window.minSize               = windowMinFrame.size;
    _window.maxSize               = NSMakeSize(CCNGridWindowWidthForColumns(7), CGFLOAT_MAX);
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

    // Title and toolbar share one row, which is what keeps the title bar shallow.
    _window.toolbarStyle = NSWindowToolbarStyleUnified;
    _window.toolbar = toolbar;

    [_window makeKeyAndOrderFront:nil];

    return _window;
}

@end
