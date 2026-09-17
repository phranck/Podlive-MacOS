//
//  Created by Frank Gregor on 30/06/2017.
//  Copyright © 2017 cocoa:naut. All rights reserved.
//

#import "CCNPreferencesBase.h"
#import "NSTextField+Tools.h"

// The room a pane keeps between its settings and the window edge.
static const CGFloat kPaneMargin = 24.0;

// A pane smaller than this looks like a letterbox under the toolbar, so the window never goes below it
// whatever the pane's own contents measure. A pane with one setting in it is the case that needs them.
static const CGFloat kMinimumPaneWidth  = 460.0;
static const CGFloat kMinimumPaneHeight = 110.0;

static const CGFloat kSettingsGridRowSpacing    = 10.0;
static const CGFloat kSettingsGridColumnSpacing = 8.0;

// Explanatory text wraps here. The window takes its width from the pane, so leaving this to the text
// would make the window as wide as the longest sentence in it.
static const CGFloat kSettingsDescriptionWidth = 300.0;


@implementation CCNPreferencesBase

- (instancetype)init {
    self = [super init];
    if (!self) return nil;

    _preferencesId = CCNPreferencesIdUndefined;

    return self;
}

- (void)loadView {
    let contentView = NSVisualEffectView.new;
    contentView.blendingMode = NSVisualEffectBlendingModeBehindWindow;
    contentView.material = NSVisualEffectMaterialWindowBackground;
    contentView.state = NSVisualEffectStateFollowsWindowActiveState;

    let settingsGrid = [NSGridView gridViewWithNumberOfColumns:2 rows:0];
    settingsGrid.translatesAutoresizingMaskIntoConstraints = NO;
    settingsGrid.rowSpacing = kSettingsGridRowSpacing;
    settingsGrid.columnSpacing = kSettingsGridColumnSpacing;

    // Labels end where the controls begin, which is what makes a column of settings read as one list
    // rather than as a set of unrelated rows.
    [settingsGrid columnAtIndex:0].xPlacement = NSGridCellPlacementTrailing;
    [settingsGrid columnAtIndex:1].xPlacement = NSGridCellPlacementLeading;
    _settingsGrid = settingsGrid;

    [contentView addSubview:settingsGrid];

    // The margins are the least the grid keeps, and it sits in the middle of whatever is left over, so
    // a pane holding one setting has it centred rather than pinned under the toolbar.
    [NSLayoutConstraint activateConstraints:@[
        [settingsGrid.topAnchor constraintGreaterThanOrEqualToAnchor:contentView.topAnchor constant:kPaneMargin],
        [settingsGrid.bottomAnchor constraintLessThanOrEqualToAnchor:contentView.bottomAnchor constant:-kPaneMargin],
        [settingsGrid.centerYAnchor constraintEqualToAnchor:contentView.centerYAnchor],

        [settingsGrid.leftAnchor constraintEqualToAnchor:contentView.leftAnchor constant:kPaneMargin],
        [settingsGrid.rightAnchor constraintEqualToAnchor:contentView.rightAnchor constant:-kPaneMargin],

        [contentView.widthAnchor constraintGreaterThanOrEqualToConstant:kMinimumPaneWidth],
        [contentView.heightAnchor constraintGreaterThanOrEqualToConstant:kMinimumPaneHeight],
    ]];

    self.view = contentView;
}

// MARK: - Settings Controls

+ (NSTextField *)settingsLabelWithString:(NSString *)labelText {
    let label = NSTextField.podliveLabel;
    label.font = [NSFont systemFontOfSize:NSFont.systemFontSize];
    label.alignment = NSTextAlignmentRight;
    label.stringValue = labelText;

    return label;
}

+ (NSTextField *)settingsDescriptionWithString:(NSString *)descriptionText {
    let description = NSTextField.podliveLabel;
    description.font = [NSFont systemFontOfSize:NSFont.smallSystemFontSize];
    description.textColor = NSColor.secondaryLabelColor;
    description.alignment = NSTextAlignmentLeft;
    description.maximumNumberOfLines = 0;
    description.stringValue = descriptionText;

    [description.widthAnchor constraintEqualToConstant:kSettingsDescriptionWidth].active = YES;

    return description;
}

// MARK: - Custom Accessors

- (NSString *)preferencesIdentifier {
    switch (self.preferencesId) {
        case CCNPreferencesIdUndefined:     return nil;
        case CCNPreferencesIdGeneral:       return @"PreferencesGeneral";
        case CCNPreferencesIdAudio:         return @"PreferencesAudio";
        case CCNPreferencesIdSync:          return @"PreferencesSync";
    }
}

@end
