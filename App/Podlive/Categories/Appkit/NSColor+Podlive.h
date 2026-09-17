//
//  Created by Frank Gregor on 01/03/2017.
//  Copyright © 2017 cocoa:naut. All rights reserved.
//

@interface NSColor (Podlive)

// MARK: - Window Toolbar
+ (NSColor *)userLoggedInStatusColor;
+ (NSColor *)userLoggedOutStatusColor;


// MARK: - Grid Items
+ (NSColor *)gridItemSubscriptionBadgeColor;
+ (NSColor *)gridItemSelectionForegroundColor;


// MARK: - Grid Section
+ (NSColor *)gridSectionHeaderColor;
+ (NSColor *)gridSectionHeaderTextColor;


// MARK: - Grid DetailView
+ (NSColor *)gridItemDetailColor;
+ (NSColor *)gridItemDetailTextColor;
+ (NSColor *)gridItemDetailTopLineColor;
+ (NSColor *)gridItemDetailBottomLineColor;


// MARK: - Player
+ (NSColor *)playerTextColor;
+ (NSColor *)playerLightenColor;


// MARK: - Player Controls
+ (NSColor *)playerButtonBorderColor;
+ (NSColor *)playerButtonHighlightColor;


@end
