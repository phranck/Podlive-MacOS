//
//  Created by Frank Gregor on 03.03.20.
//  Copyright © 2020 cocoa:naut. All rights reserved.
//

@class CCNSearchViewController;

@protocol CCNSearchViewControllerDelegate <NSObject>
@optional

/**
 Sent when the user presses Escape in the search field.

 The delegate owns the bar's position on screen, so it drives the whole dismissal: it slides the bar
 back out and calls -reset to put the grid back.

 @param searchViewController The controller whose field was dismissed.
 */
- (void)searchViewControllerWantsDismissal:(CCNSearchViewController *)searchViewController;
@end


/**
 The search bar above the channel grid.

 What is typed goes straight into CCNChannelManager.searchTerm, so the grid narrows as the user types
 without this controller knowing anything about the grid.
 */
@interface CCNSearchViewController : NSViewController

@property (nonatomic, weak) id<CCNSearchViewControllerDelegate> delegate;
@property (nonatomic, readonly) BOOL isVisible;

/** Puts the caret in the search field. Call it once the bar has come into view. */
- (void)beginEditing;

/** Empties the field and clears the search term, which puts the grid back to the full list. */
- (void)reset;

@end

FOUNDATION_EXTERN const CGFloat kCCNSearchViewHeight;
