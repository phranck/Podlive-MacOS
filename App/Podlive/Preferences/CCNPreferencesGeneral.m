//
//  Created by Frank Gregor on 04/03/2017.
//  Copyright © 2017 cocoa:naut. All rights reserved.
//

@import ServiceManagement;

#import "CCNPreferencesGeneral.h"
#import "NSAppearance+Podlive.h"
#import "NSImage+Podlive.h"
#import "NSTextField+Tools.h"
#import "NSUserDefaults+Podlive.h"

static const CGFloat kThumbnailWidth  = 76.0;
static const CGFloat kThumbnailHeight = 48.0;

// The space between a thumbnail and the ring that marks it as chosen, so the ring reads as around it
// rather than as part of it.
static const CGFloat kSelectionRingInset = 3.0;
static const CGFloat kSelectionRingWidth = 3.0;

static const CGFloat kThumbnailCornerRadius = 6.0;

static const CGFloat kOptionSpacing = 12.0;
static const CGFloat kLabelSpacing  = 4.0;

// What separates one group of settings from the next, on top of the spacing the grid leaves between
// two rows of the same group. Where Podlive lives and how it looks are two subjects, and this is what
// says so.
static const CGFloat kSettingGroupTopPadding = 20.0;

// The covers drawn inside the window mock, which are what carries the colour the greyscale setting
// takes away. Three of them, because that is a row.
static const NSUInteger kMockCoverCount = 3;

// The player bar drawn in the third picker: how far it stands in from the sides, how much of the height
// it leaves above and below itself, and the two marks in it.
static const CGFloat kPlayerBarInset = 6.0;
static const CGFloat kPlayerBarVerticalShare = 0.3;
static const CGFloat kPlayerBarCoverInset = 2.0;
static const CGFloat kPlayerBarMarkHeight = 2.0;

// What stands in for a cover in that picture. Any colour would do, so it is one far enough from the
// usual accent colour that the dynamic thumbnail and the system one never look alike.
#define kSampleCoverHue        0.93
#define kSampleCoverSaturation 0.55
#define kSampleCoverColor [NSColor colorWithHue:kSampleCoverHue saturation:kSampleCoverSaturation brightness:0.62 alpha:1.0]


#pragma mark - CCNPreferencesOption

/**
 One choice in a picker: a small picture of what Podlive will look like, ringed whilst it is the chosen
 one, reporting a click.

 Subclasses draw the picture and nothing else. Everything around it is shared, which is what makes two
 pickers in this pane read as two of the same thing rather than as two designs.
 */
@interface CCNPreferencesOption : NSView

/** What this option stands for, handed back when it is clicked. */
@property (nonatomic, assign) NSInteger value;

@property (nonatomic, assign, getter=isSelected) BOOL selected;
@property (nonatomic, copy) void (^selectionHandler)(NSInteger value);

+ (instancetype)optionWithValue:(NSInteger)value;

/**
 Where a subclass draws its picture.

 @param rect   The area inside the ring.
 @param radius The rounding that area is drawn with.
 */
- (void)drawThumbnailInRect:(NSRect)rect radius:(CGFloat)radius;

/**
 A desktop with a window on it, small enough to read as a picture of the app rather than as a control.

 Both pickers draw this, one to show the two appearances and one to show what an inactive window does
 to its covers.

 @param rect   Where to draw it.
 @param radius The rounding of the desktop behind it.
 @param dark   Whether to draw it in the dark appearance.
 @return Where the window itself ended up, so a caller can draw inside it.
 */
- (NSRect)drawWindowMockInRect:(NSRect)rect radius:(CGFloat)radius dark:(BOOL)dark;

/** Whether this pane is being drawn in the dark appearance at this moment. */
@property (nonatomic, readonly) BOOL drawsDark;

@end

@implementation CCNPreferencesOption

+ (instancetype)optionWithValue:(NSInteger)value {
    let option = [[self alloc] initWithFrame:NSMakeRect(0, 0, kThumbnailWidth, kThumbnailHeight)];
    option.translatesAutoresizingMaskIntoConstraints = NO;
    option.value = value;

    [NSLayoutConstraint activateConstraints:@[
        [option.widthAnchor constraintEqualToConstant:kThumbnailWidth],
        [option.heightAnchor constraintEqualToConstant:kThumbnailHeight],
    ]];

    return option;
}

- (void)setSelected:(BOOL)selected {
    if (_selected == selected) {
        return;
    }

    _selected = selected;
    [self setNeedsDisplay:YES];
}

- (void)mouseUp:(NSEvent *)event {
    if (self.selectionHandler) {
        self.selectionHandler(self.value);
    }
}

// MARK: - Drawing

- (void)drawRect:(NSRect)dirtyRect {
    [self drawThumbnailInRect:NSInsetRect(self.bounds, kSelectionRingInset, kSelectionRingInset)
                       radius:kThumbnailCornerRadius];

    if (!self.isSelected) {
        return;
    }

    let ringRect = NSInsetRect(self.bounds, kSelectionRingWidth / 2, kSelectionRingWidth / 2);
    let ringRadius = kThumbnailCornerRadius + kSelectionRingInset;
    let ringPath = [NSBezierPath bezierPathWithRoundedRect:ringRect xRadius:ringRadius yRadius:ringRadius];
    ringPath.lineWidth = kSelectionRingWidth;
    [NSColor.controlAccentColor setStroke];
    [ringPath stroke];
}

- (void)drawThumbnailInRect:(NSRect)rect radius:(CGFloat)radius {
    // Drawn by subclasses.
}

- (NSRect)drawWindowMockInRect:(NSRect)rect radius:(CGFloat)radius dark:(BOOL)dark {
    let backgroundColor = (dark ? [NSColor colorWithWhite:0.16 alpha:1.0] : [NSColor colorWithWhite:0.90 alpha:1.0]);
    let windowColor     = (dark ? [NSColor colorWithWhite:0.26 alpha:1.0] : [NSColor colorWithWhite:1.00 alpha:1.0]);
    let barColor        = (dark ? [NSColor colorWithWhite:0.36 alpha:1.0] : [NSColor colorWithWhite:0.80 alpha:1.0]);

    let backgroundPath = [NSBezierPath bezierPathWithRoundedRect:rect xRadius:radius yRadius:radius];
    [backgroundColor setFill];
    [backgroundPath fill];

    // The window sits in the lower right of the desktop, the way the system's own picture shows it.
    let windowRect = NSOffsetRect(NSInsetRect(rect, NSWidth(rect) * 0.18, NSHeight(rect) * 0.22),
                                  0, -NSHeight(rect) * 0.06);
    let windowPath = [NSBezierPath bezierPathWithRoundedRect:windowRect xRadius:radius / 2 yRadius:radius / 2];
    [windowColor setFill];
    [windowPath fill];

    // The bar across its top, standing in for the title bar.
    let barRect = NSMakeRect(NSMinX(windowRect) + 3, NSMaxY(windowRect) - 6, NSWidth(windowRect) - 6, 3);
    let barPath = [NSBezierPath bezierPathWithRoundedRect:barRect xRadius:1.5 yRadius:1.5];
    [barColor setFill];
    [barPath fill];

    return windowRect;
}

- (BOOL)drawsDark {
    let matched = [self.effectiveAppearance bestMatchFromAppearancesWithNames:@[ NSAppearanceNameAqua, NSAppearanceNameDarkAqua ]];

    return [matched isEqualToString:NSAppearanceNameDarkAqua];
}

@end


#pragma mark - CCNAppearanceOption

/** One of the three appearances, drawn as the desktop it produces. */
@interface CCNAppearanceOption : CCNPreferencesOption
@end

@implementation CCNAppearanceOption

- (void)drawThumbnailInRect:(NSRect)rect radius:(CGFloat)radius {
    // Auto is drawn as both halves of the same picture, which is what says it follows whatever macOS
    // is doing rather than being a third look of its own.
    switch ((CCNApplicationAppearance)self.value) {
        case CCNApplicationAppearanceLight:
            [self drawWindowMockInRect:rect radius:radius dark:NO];
            break;

        case CCNApplicationAppearanceDark:
            [self drawWindowMockInRect:rect radius:radius dark:YES];
            break;

        case CCNApplicationAppearanceAuto: {
            [NSGraphicsContext saveGraphicsState];
            [NSBezierPath clipRect:NSMakeRect(NSMinX(rect), NSMinY(rect), NSWidth(rect) / 2, NSHeight(rect))];
            [self drawWindowMockInRect:rect radius:radius dark:NO];
            [NSGraphicsContext restoreGraphicsState];

            [NSGraphicsContext saveGraphicsState];
            [NSBezierPath clipRect:NSMakeRect(NSMidX(rect), NSMinY(rect), NSWidth(rect) / 2, NSHeight(rect))];
            [self drawWindowMockInRect:rect radius:radius dark:YES];
            [NSGraphicsContext restoreGraphicsState];
            break;
        }
    }
}

@end


#pragma mark - CCNDesaturationOption

/**
 What an inactive window looks like: the same window with a row of covers in it, in colour or in grey.

 The grey one is the coloured one put through the same conversion the window itself uses, so the
 picture shows what the setting does rather than an impression of it.
 */
@interface CCNDesaturationOption : CCNPreferencesOption
@end

@implementation CCNDesaturationOption

- (void)drawThumbnailInRect:(NSRect)rect radius:(CGFloat)radius {
    let windowRect = [self drawWindowMockInRect:rect radius:radius dark:self.drawsDark];
    let greyscale = (self.value != 0);

    let coverColors = @[ NSColor.systemRedColor, NSColor.systemTealColor, NSColor.systemYellowColor ];

    // A row of covers under the title bar, measured off the window so they stay in it whatever size the
    // thumbnail is asked to be.
    let coverEdge = NSHeight(windowRect) * 0.36;
    let coverSpacing = coverEdge * 0.30;
    let rowWidth = (kMockCoverCount * coverEdge) + ((kMockCoverCount - 1) * coverSpacing);
    let firstLeft = NSMidX(windowRect) - (rowWidth / 2);
    let coverBottom = NSMinY(windowRect) + ((NSHeight(windowRect) - 6 - coverEdge) / 2);

    for (NSUInteger index = 0; index < kMockCoverCount; index++) {
        var coverColor = (NSColor *)coverColors[index];
        if (greyscale) {
            coverColor = [coverColor colorUsingColorSpace:NSColorSpace.genericGrayColorSpace] ?: coverColor;
        }

        let coverRect = NSMakeRect(firstLeft + (index * (coverEdge + coverSpacing)), coverBottom, coverEdge, coverEdge);
        [coverColor setFill];
        [[NSBezierPath bezierPathWithRoundedRect:coverRect xRadius:2.0 yRadius:2.0] fill];
    }
}

@end


#pragma mark - CCNPlayerTintOption

/**
 Where the player takes its colour from, drawn as the bar it produces.

 The dynamic one is drawn in a colour of its own rather than in the accent, because the two thumbnails
 stand beside one another and a Mac set to blue would otherwise show the same picture twice.
 */
@interface CCNPlayerTintOption : CCNPreferencesOption
@end

@implementation CCNPlayerTintOption

- (void)drawThumbnailInRect:(NSRect)rect radius:(CGFloat)radius {
    let dark = self.drawsDark;
    let backgroundColor = (dark ? [NSColor colorWithWhite:0.16 alpha:1.0] : [NSColor colorWithWhite:0.90 alpha:1.0]);
    [backgroundColor setFill];
    [[NSBezierPath bezierPathWithRoundedRect:rect xRadius:radius yRadius:radius] fill];

    let barRect = NSInsetRect(rect, kPlayerBarInset, NSHeight(rect) * kPlayerBarVerticalShare);
    let barRadius = NSHeight(barRect) / 2;
    [[self barColorForDark:dark] setFill];
    [[NSBezierPath bezierPathWithRoundedRect:barRect xRadius:barRadius yRadius:barRadius] fill];

    // The cover at the left end, which is what the dynamic setting reads its colour from.
    let coverEdge = NSHeight(barRect) - (2 * kPlayerBarCoverInset);
    let coverRect = NSMakeRect(NSMinX(barRect) + kPlayerBarCoverInset,
                               NSMinY(barRect) + kPlayerBarCoverInset,
                               coverEdge, coverEdge);
    [[self coverColor] setFill];
    [[NSBezierPath bezierPathWithOvalInRect:coverRect] fill];

    // Two marks standing for everything the bar draws.
    [[self markColor] setFill];
    let markLeft = NSMaxX(coverRect) + kPlayerBarCoverInset;
    let markWidth = NSMaxX(barRect) - markLeft - kPlayerBarCoverInset;
    for (NSUInteger index = 0; index < 2; index++) {
        let markRect = NSMakeRect(markLeft,
                                  NSMidY(barRect) + (index == 0 ? 1.0 : -kPlayerBarMarkHeight - 2.0),
                                  markWidth * (index == 0 ? 1.0 : 0.6),
                                  kPlayerBarMarkHeight);
        [[NSBezierPath bezierPathWithRoundedRect:markRect xRadius:kPlayerBarMarkHeight / 2 yRadius:kPlayerBarMarkHeight / 2] fill];
    }
}

- (NSColor *)barColorForDark:(BOOL)dark {
    switch ((CCNPlayerTintMode)self.value) {
        case CCNPlayerTintModeNone:
            return (dark ? [NSColor colorWithWhite:0.32 alpha:1.0] : [NSColor colorWithWhite:0.55 alpha:1.0]);

        case CCNPlayerTintModeDynamic:
            return kSampleCoverColor;

        case CCNPlayerTintModeSystem:
            return NSColor.controlAccentColor;
    }
}

- (NSColor *)coverColor {
    return (self.value == CCNPlayerTintModeSystem ? NSColor.controlAccentColor : kSampleCoverColor);
}

// White in every picture of this picker, because what colour the marks take is what the picker below
// this one is about.
- (NSColor *)markColor {
    return NSColor.whiteColor;
}

@end


#pragma mark - CCNPlayerDecorationOption

/**
 Whether what the player draws on itself takes the colour too, drawn as the bar it produces.

 The bar behind the marks carries the colour in both pictures, because this picker is about the marks
 and nothing else.
 */
@interface CCNPlayerDecorationOption : CCNPlayerTintOption
@end

@implementation CCNPlayerDecorationOption

- (NSColor *)barColorForDark:(BOOL)dark {
    return kSampleCoverColor;
}

- (NSColor *)coverColor {
    return kSampleCoverColor;
}

- (NSColor *)markColor {
    if (self.value == 0) {
        return NSColor.whiteColor;
    }

    // The same colour the bar carries, taken to where it stands on it, which is what the player does
    // with it.
    return [NSColor colorWithHue:kSampleCoverHue saturation:kSampleCoverSaturation brightness:0.92 alpha:1.0];
}

@end


#pragma mark - CCNPreferencesGeneral

@interface CCNPreferencesGeneral ()
@property (nonatomic, strong) NSButton *launchAtLoginCheckbox;
@property (nonatomic, strong) NSPopUpButton *presencePopup;
@property (nonatomic, strong) NSArray<CCNPreferencesOption *> *appearanceOptions;
@property (nonatomic, strong) NSArray<CCNPreferencesOption *> *desaturationOptions;
@property (nonatomic, strong) NSArray<CCNPreferencesOption *> *playerTintOptions;
@property (nonatomic, strong) NSArray<CCNPreferencesOption *> *playerDecorationOptions;
@property (nonatomic, strong) NSButton *spectrumCheckbox;
@end

@implementation CCNPreferencesGeneral

- (instancetype)init {
    self = [super init];
    if (!self) return nil;

    self.preferencesId = CCNPreferencesIdGeneral;

    return self;
}

- (void)viewDidLoad {
    [super viewDidLoad];

    [self setupUI];
}

- (void)viewWillAppear {
    [super viewWillAppear];

    // Somebody can take Podlive out of the login items in System Settings whilst this pane is shut, and
    // the system is what holds that answer, so it is asked again every time the pane is looked at.
    [self updateUI];
}

- (void)setupUI {
    [self addLaunchAtLoginRow];
    [self addPresenceRow];
    [self addAppearanceRow];
    [self addDesaturationRow];
    [self addPlayerTintRow];
    [self addPlayerDecorationRow];
    [self addSpectrumRow];

    [self updateUI];
}

// MARK: - Setup

- (void)addLaunchAtLoginRow {
    let launchAtLoginCheckbox = [NSButton checkboxWithTitle:NSLocalizedString(@"Launch at Login", @"General Checkbox")
                                                     target:self
                                                     action:@selector(toggleLaunchAtLogin:)];
    launchAtLoginCheckbox.translatesAutoresizingMaskIntoConstraints = NO;
    self.launchAtLoginCheckbox = launchAtLoginCheckbox;

    [self.settingsGrid addRowWithViews:@[
        [CCNPreferencesBase settingsLabelWithString:NSLocalizedString(@"Start-up", @"General Checkbox Label")],
        launchAtLoginCheckbox
    ]];
}

- (void)addPresenceRow {
    let presencePopup = NSPopUpButton.new;
    presencePopup.translatesAutoresizingMaskIntoConstraints = NO;
    [presencePopup addItemsWithTitles:@[
        NSLocalizedString(@"Dock", @"Application Presence Item"),
        NSLocalizedString(@"Menu Bar", @"Application Presence Item"),
        NSLocalizedString(@"Dock and Menu Bar", @"Application Presence Item")
    ]];
    presencePopup.target = self;
    presencePopup.action = @selector(choosePresence:);
    self.presencePopup = presencePopup;

    [self.settingsGrid addRowWithViews:@[
        [CCNPreferencesBase settingsLabelWithString:NSLocalizedString(@"Show Podlive in", @"Application Presence Label")],
        presencePopup
    ]];

    [self addDescription:NSLocalizedString(@"Podlive keeps running either way. Without the Dock icon the window is opened from the menu bar.", @"Prefs: Application Presence Description")];
}

- (void)addAppearanceRow {
    let options = @[
        [CCNAppearanceOption optionWithValue:CCNApplicationAppearanceLight],
        [CCNAppearanceOption optionWithValue:CCNApplicationAppearanceDark],
        [CCNAppearanceOption optionWithValue:CCNApplicationAppearanceAuto]
    ];
    let titles = @[
        NSLocalizedString(@"Light", @"Appearance choice"),
        NSLocalizedString(@"Dark", @"Appearance choice"),
        NSLocalizedString(@"Auto", @"Appearance choice, follows the system setting")
    ];

    @weakify(self);
    for (CCNPreferencesOption *theOption in options) {
        theOption.selectionHandler = ^(NSInteger value) {
            @strongify(self);
            NSAppearance.applicationAppearance = (CCNApplicationAppearance)value;
            [self updateUI];
        };
    }
    self.appearanceOptions = options;

    let appearanceRow = [self.settingsGrid addRowWithViews:@[
        [CCNPreferencesBase settingsLabelWithString:NSLocalizedString(@"Appearance", @"Appearance Selector Label")],
        [self pickerWithOptions:options titles:titles]
    ]];

    // Where Podlive lives and how it looks are two subjects, and the row spacing alone does not say so.
    appearanceRow.topPadding = kSettingGroupTopPadding;

    [self addDescription:NSLocalizedString(@"Auto follows what macOS is set to.", @"Prefs: Appearance Description")];
}

- (void)addDesaturationRow {
    let options = @[
        [CCNDesaturationOption optionWithValue:0],
        [CCNDesaturationOption optionWithValue:1]
    ];
    let titles = @[
        NSLocalizedString(@"In Colour", @"Inactive window choice"),
        NSLocalizedString(@"Greyscale", @"Inactive window choice")
    ];

    @weakify(self);
    for (CCNPreferencesOption *theOption in options) {
        theOption.selectionHandler = ^(NSInteger value) {
            @strongify(self);
            NSUserDefaults.standardUserDefaults.desaturatesWhenWindowIsInactive = (value != 0);
            [self updateUI];
        };
    }
    self.desaturationOptions = options;

    [self.settingsGrid addRowWithViews:@[
        [CCNPreferencesBase settingsLabelWithString:NSLocalizedString(@"Inactive Window", @"Inactive window Selector Label")],
        [self pickerWithOptions:options titles:titles]
    ]];

    [self addDescription:NSLocalizedString(@"Whilst another window is in front, the covers can keep their colour or give it up, which leaves whatever you are working in the only colourful thing on screen.", @"Prefs: Inactive Window Description")];
}

- (void)addPlayerTintRow {
    let options = @[
        [CCNPlayerTintOption optionWithValue:CCNPlayerTintModeNone],
        [CCNPlayerTintOption optionWithValue:CCNPlayerTintModeDynamic],
        [CCNPlayerTintOption optionWithValue:CCNPlayerTintModeSystem]
    ];
    let titles = @[
        NSLocalizedString(@"None", @"Player colour choice"),
        NSLocalizedString(@"Dynamic", @"Player colour choice, taken from the cover"),
        NSLocalizedString(@"System", @"Player colour choice, the system accent colour")
    ];

    @weakify(self);
    for (CCNPreferencesOption *theOption in options) {
        theOption.selectionHandler = ^(NSInteger value) {
            @strongify(self);
            NSUserDefaults.standardUserDefaults.playerTintMode = (CCNPlayerTintMode)value;
            [self updateUI];
        };
    }
    self.playerTintOptions = options;

    [self.settingsGrid addRowWithViews:@[
        [CCNPreferencesBase settingsLabelWithString:NSLocalizedString(@"Player Colour", @"Player colour Selector Label")],
        [self pickerWithOptions:options titles:titles]
    ]];

    [self addDescription:NSLocalizedString(@"Dynamic takes the colour of the cover of whatever is playing, so the player changes with the podcast. System takes the accent colour from System Settings.", @"Prefs: Player Colour Description")];
}

- (void)addPlayerDecorationRow {
    let options = @[
        [CCNPlayerDecorationOption optionWithValue:0],
        [CCNPlayerDecorationOption optionWithValue:1]
    ];
    let titles = @[
        NSLocalizedString(@"Neutral", @"Player decorations choice"),
        NSLocalizedString(@"Tinted", @"Player decorations choice, in the colour of the cover")
    ];

    @weakify(self);
    for (CCNPreferencesOption *theOption in options) {
        theOption.selectionHandler = ^(NSInteger value) {
            @strongify(self);
            NSUserDefaults.standardUserDefaults.tintsPlayerDecorations = (value != 0);
            [self updateUI];
        };
    }
    self.playerDecorationOptions = options;

    [self.settingsGrid addRowWithViews:@[
        [CCNPreferencesBase settingsLabelWithString:NSLocalizedString(@"Player Controls", @"Player decorations Selector Label")],
        [self pickerWithOptions:options titles:titles]
    ]];

    [self addDescription:NSLocalizedString(@"The title, the figures, the symbols, the buttons and the analyser are drawn in black or white, whichever reads on the player, or in the player's own colour.", @"Prefs: Player Controls Description")];
}

// What the player draws beside the cover art whilst something is playing. It belongs with the other
// settings about how Podlive looks rather than with the ones about sound: nothing about it is heard.
- (void)addSpectrumRow {
    let spectrumCheckbox = [NSButton checkboxWithTitle:NSLocalizedString(@"Show the spectrum in the player", @"Player Checkbox")
                                                target:self
                                                action:@selector(toggleSpectrum:)];
    spectrumCheckbox.translatesAutoresizingMaskIntoConstraints = NO;
    self.spectrumCheckbox = spectrumCheckbox;

    [self.settingsGrid addRowWithViews:@[
        [CCNPreferencesBase settingsLabelWithString:NSLocalizedString(@"Analyzer", @"Player Checkbox Label")],
        spectrumCheckbox
    ]];

    [self addDescription:NSLocalizedString(@"The bars in the player, in the menu bar and in the panel it opens. Switched off, nothing is measured at all.", @"Prefs: Analyzer Description")];
}

// A sentence under the setting it explains, in the column the setting stands in. The empty cell keeps
// it out of the label column, which is where the name of the next setting goes.
- (void)addDescription:(NSString *)description {
    [self.settingsGrid addRowWithViews:@[
        NSGridCell.emptyContentView,
        [CCNPreferencesBase settingsDescriptionWithString:description]
    ]];
}

// A row of choices, each with its name under it. Both pickers in this pane are built here, so they
// stand the same distance apart and carry their names in the same place.
- (NSStackView *)pickerWithOptions:(NSArray<CCNPreferencesOption *> *)options titles:(NSArray<NSString *> *)titles {
    let columns = NSMutableArray.new;

    for (NSUInteger index = 0; index < options.count; index++) {
        let label = NSTextField.podliveLabel;
        label.font = [NSFont systemFontOfSize:NSFont.smallSystemFontSize];
        label.alignment = NSTextAlignmentCenter;
        label.stringValue = titles[index];

        let column = [NSStackView stackViewWithViews:@[ options[index], label ]];
        column.orientation = NSUserInterfaceLayoutOrientationVertical;
        column.spacing = kLabelSpacing;
        [columns addObject:column];
    }

    let picker = [NSStackView stackViewWithViews:columns];
    picker.orientation = NSUserInterfaceLayoutOrientationHorizontal;
    picker.alignment = NSLayoutAttributeTop;
    picker.spacing = kOptionSpacing;

    return picker;
}

// MARK: - Actions

// The system holds whether Podlive is a login item, so the checkbox is put back to what the system says
// rather than to what was clicked. A refusal then shows as the box springing back, which is the truth.
- (void)toggleLaunchAtLogin:(NSButton *)sender {
    NSError *error = nil;
    let service = SMAppService.mainAppService;
    let succeeded = (sender.state == NSControlStateValueOn
                     ? [service registerAndReturnError:&error]
                     : [service unregisterAndReturnError:&error]);

    if (!succeeded) {
        CCNLogError(@"could not change the login item: %@", error.localizedDescription);
    }

    [self updateUI];
}

- (void)toggleSpectrum:(NSButton *)sender {
    NSUserDefaults.standardUserDefaults.showsSpectrumAnalyzer = (sender.state == NSControlStateValueOn);
}

- (void)choosePresence:(NSPopUpButton *)sender {
    NSUserDefaults.standardUserDefaults.applicationPresence = (CCNApplicationPresence)sender.indexOfSelectedItem;
}

// MARK: - Helper

- (void)updateUI {
    let defaults = NSUserDefaults.standardUserDefaults;

    self.launchAtLoginCheckbox.state = (SMAppService.mainAppService.status == SMAppServiceStatusEnabled
                                        ? NSControlStateValueOn
                                        : NSControlStateValueOff);

    [self.presencePopup selectItemAtIndex:defaults.applicationPresence];

    let chosenAppearance = NSAppearance.applicationAppearance;
    for (CCNPreferencesOption *theOption in self.appearanceOptions) {
        theOption.selected = (theOption.value == chosenAppearance);
    }

    let desaturates = defaults.desaturatesWhenWindowIsInactive;
    for (CCNPreferencesOption *theOption in self.desaturationOptions) {
        theOption.selected = ((theOption.value != 0) == desaturates);
    }

    let tintMode = defaults.playerTintMode;
    for (CCNPreferencesOption *theOption in self.playerTintOptions) {
        theOption.selected = (theOption.value == tintMode);
    }

    self.spectrumCheckbox.state = (defaults.showsSpectrumAnalyzer ? NSControlStateValueOn : NSControlStateValueOff);

    let tintsDecorations = defaults.tintsPlayerDecorations;
    for (CCNPreferencesOption *theOption in self.playerDecorationOptions) {
        theOption.selected = ((theOption.value != 0) == tintsDecorations);
    }
}

// MARK: - CCNPreferencesWindowControllerProtocol

- (NSString *)preferenceIdentifier  { return self.preferencesIdentifier; }
- (NSString *)preferenceTitle       { return NSLocalizedString(@"General", @"Preferences ViewController Title"); }

- (NSImage *)preferenceIcon {
    return [NSImage hierarchicalSymbolNamed:@"gearshape"
                                  pointSize:kCCNToolbarSymbolPointSize
                                description:NSLocalizedString(@"General settings", @"Preferences toolbar symbol")];
}

@end
