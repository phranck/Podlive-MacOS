//
//  Created by Frank Gregor on 30/06/2017.
//  Copyright © 2017 cocoa:naut. All rights reserved.
//

typedef NS_ENUM(NSInteger, CCNPreferencesId) {
    CCNPreferencesIdUndefined  = -1,
    CCNPreferencesIdGeneral = 0,
    CCNPreferencesIdAudio,
    CCNPreferencesIdSync,
};

/**
 What every preferences pane has in common: the window background it sits on and the grid its settings
 are laid out in.

 A subclass fills `settingsGrid` in -viewDidLoad and adds nothing else, so the panes line their labels
 up against one another and the window can take its size from whichever one is showing.
 */
@interface CCNPreferencesBase : NSViewController

@property (nonatomic, assign) CCNPreferencesId preferencesId;
@property (nonatomic, readonly) NSString *_Nullable preferencesIdentifier;

/**
 The grid the pane lays its settings out in.

 It has two columns: labels on the left, ending flush against the middle, and controls on the right,
 starting there. Each setting is one row, added with -addRowWithViews:.
 */
@property (nonatomic, readonly) NSGridView *_Nonnull settingsGrid;

/**
 A label for the grid's left column, saying what the control beside it changes.

 @param labelText The wording, already localized.
 @return The label, ready to go into a grid row.
 */
+ (NSTextField *_Nonnull)settingsLabelWithString:(NSString *_Nonnull)labelText;

/**
 A quieter, wrapping label for the grid's right column, explaining what the control above it does.

 It wraps at a fixed width, because the window takes its own width from this pane and would otherwise
 grow as wide as the longest sentence.

 @param descriptionText The wording, already localized.
 @return The label, ready to go into a grid row.
 */
+ (NSTextField *_Nonnull)settingsDescriptionWithString:(NSString *_Nonnull)descriptionText;

/**
 The symbol a pane shows in the toolbar.

 Drawn hierarchically, so the parts of the symbol keep their own weights instead of flattening into one
 flat silhouette. A symbol with no hierarchical variant comes back monochrome, which is what it would
 have been anyway.

 @param symbolName  The SF Symbol name.
 @param description What the symbol shows, read out by VoiceOver.
 @return The symbol, or nil when this system carries no symbol under that name.
 */
+ (NSImage *_Nullable)preferenceSymbolNamed:(NSString *_Nonnull)symbolName
                               description:(NSString *_Nonnull)description;

@end
