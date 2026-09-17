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

/**
 The colour every label, icon and control in the player bar draws in.

 One colour for all of them, so the bar reads as a single row rather than as several controls that
 happen to sit beside one another.
 */
+ (NSColor *)playerForegroundColor;

/**
 The same colour for a control the pointer is resting on.

 It differs in weight rather than in hue, because a hover is a state of a control and not a different
 kind of thing.
 */
+ (NSColor *)playerForegroundHoverColor;

/**
 The part of the volume slider that is not filled in.

 The same colour again, faint enough to read as a groove behind the filled part.
 */
+ (NSColor *)playerTrackColor;


@end
