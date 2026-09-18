//
//  Created by Frank Gregor on 01/03/2017.
//  Copyright © 2017 cocoa:naut. All rights reserved.
//

/**
 The handful of colours Podlive decides for itself.

 Everything else comes straight from AppKit at the place it is used, because a system colour follows
 the appearance, the accent, and the accessibility settings for contrast on its own. Only a colour that
 carries a decision of the app's own belongs here.
 */
@interface NSColor (Podlive)

// MARK: - Title bar

/**
 What lies behind the chosen segment of the filter, and behind the search field whilst it is open.

 One colour for one meaning: a control carries it when it is showing something rather than offering it.
 */
+ (NSColor *)toolbarSelectionColor;

/** The lighter version of it that follows the pointer, so every control answers a hover the same way. */
+ (NSColor *)toolbarHoverColor;


// MARK: - Account status

/** The ring around the avatar whilst somebody is signed in. */
+ (NSColor *)userLoggedInStatusColor;

/** The ring around the avatar whilst nobody is. */
+ (NSColor *)userLoggedOutStatusColor;


// MARK: - Subscriptions

/** The star on a subscribed podcast, and the button that puts it there. */
+ (NSColor *)subscriptionColor;


// MARK: - Channel detail

/**
 The line round the panel that opens under a podcast, arrow included.

 Brighter than a separator, because it traces a panel that floats above the grid rather than dividing
 two things that sit side by side.
 */
+ (NSColor *)channelDetailBorderColor;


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
