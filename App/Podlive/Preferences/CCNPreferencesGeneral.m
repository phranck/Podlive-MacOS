//
//  Created by Frank Gregor on 04/03/2017.
//  Copyright © 2017 cocoa:naut. All rights reserved.
//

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

static const CGFloat kOptionSpacing = 12.0;
static const CGFloat kLabelSpacing  = 4.0;

// What the checkbox under the appearance picker keeps clear of it, on top of the spacing every row has.
static const CGFloat kAppearanceCheckboxTopPadding = 10.0;


#pragma mark - CCNAppearanceOption

/**
 One choice in the appearance picker: a thumbnail of what the app will look like, with its name under
 it, that reports a click to its handler.
 */
@interface CCNAppearanceOption : NSView
@property (nonatomic, assign) CCNApplicationAppearance appearanceMode;
@property (nonatomic, assign, getter=isSelected) BOOL selected;
@property (nonatomic, copy) void (^selectionHandler)(CCNApplicationAppearance appearance);
@end

@implementation CCNAppearanceOption

+ (instancetype)optionForAppearance:(CCNApplicationAppearance)appearance {
    let option = [[self alloc] initWithFrame:NSMakeRect(0, 0, kThumbnailWidth, kThumbnailHeight)];
    option.translatesAutoresizingMaskIntoConstraints = NO;
    option.appearanceMode = appearance;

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
        self.selectionHandler(self.appearanceMode);
    }
}

// MARK: - Drawing

- (void)drawRect:(NSRect)dirtyRect {
    let thumbnailRect = NSInsetRect(self.bounds, kSelectionRingInset, kSelectionRingInset);
    let cornerRadius = 6.0;

    // Auto is drawn as both halves of the same picture, which is what says it follows whatever macOS
    // is doing rather than being a third look of its own.
    switch (self.appearanceMode) {
        case CCNApplicationAppearanceLight:
            [self drawWindowMockInRect:thumbnailRect radius:cornerRadius dark:NO];
            break;

        case CCNApplicationAppearanceDark:
            [self drawWindowMockInRect:thumbnailRect radius:cornerRadius dark:YES];
            break;

        case CCNApplicationAppearanceAuto: {
            [NSGraphicsContext saveGraphicsState];
            let leftHalf = NSMakeRect(NSMinX(thumbnailRect), NSMinY(thumbnailRect), NSWidth(thumbnailRect) / 2, NSHeight(thumbnailRect));
            [NSBezierPath clipRect:leftHalf];
            [self drawWindowMockInRect:thumbnailRect radius:cornerRadius dark:NO];
            [NSGraphicsContext restoreGraphicsState];

            [NSGraphicsContext saveGraphicsState];
            let rightHalf = NSMakeRect(NSMidX(thumbnailRect), NSMinY(thumbnailRect), NSWidth(thumbnailRect) / 2, NSHeight(thumbnailRect));
            [NSBezierPath clipRect:rightHalf];
            [self drawWindowMockInRect:thumbnailRect radius:cornerRadius dark:YES];
            [NSGraphicsContext restoreGraphicsState];
            break;
        }
    }

    if (self.isSelected) {
        let ringRect = NSInsetRect(self.bounds, kSelectionRingWidth / 2, kSelectionRingWidth / 2);
        let ringPath = [NSBezierPath bezierPathWithRoundedRect:ringRect xRadius:cornerRadius + kSelectionRingInset yRadius:cornerRadius + kSelectionRingInset];
        ringPath.lineWidth = kSelectionRingWidth;
        [NSColor.controlAccentColor setStroke];
        [ringPath stroke];
    }
}

// A desktop with a window on it, small enough to read as a picture of the app rather than as a control.
- (void)drawWindowMockInRect:(NSRect)rect radius:(CGFloat)radius dark:(BOOL)dark {
    let backgroundColor = (dark ? [NSColor colorWithWhite:0.16 alpha:1.0] : [NSColor colorWithWhite:0.90 alpha:1.0]);
    let windowColor     = (dark ? [NSColor colorWithWhite:0.26 alpha:1.0] : [NSColor colorWithWhite:1.00 alpha:1.0]);
    let barColor        = (dark ? [NSColor colorWithWhite:0.36 alpha:1.0] : [NSColor colorWithWhite:0.80 alpha:1.0]);

    let backgroundPath = [NSBezierPath bezierPathWithRoundedRect:rect xRadius:radius yRadius:radius];
    [backgroundColor setFill];
    [backgroundPath fill];

    // The window sits in the lower right of the desktop, the way the system's own picture shows it.
    let windowRect = NSInsetRect(rect, NSWidth(rect) * 0.18, NSHeight(rect) * 0.22);
    let windowPath = [NSBezierPath bezierPathWithRoundedRect:NSOffsetRect(windowRect, 0, -NSHeight(rect) * 0.06)
                                                     xRadius:radius / 2
                                                     yRadius:radius / 2];
    [windowColor setFill];
    [windowPath fill];

    // The bar across its top, standing in for the title bar.
    let barRect = NSMakeRect(NSMinX(windowRect) + 3, NSMaxY(windowRect) - NSHeight(rect) * 0.06 - 6, NSWidth(windowRect) - 6, 3);
    let barPath = [NSBezierPath bezierPathWithRoundedRect:barRect xRadius:1.5 yRadius:1.5];
    [barColor setFill];
    [barPath fill];
}

@end


#pragma mark - CCNPreferencesGeneral

@interface CCNPreferencesGeneral ()
@property (nonatomic, strong) NSArray<CCNAppearanceOption *> *appearanceOptions;
@property (nonatomic, strong) NSButton *desaturationCheckbox;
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

- (void)setupUI {
    let appearances = @[ @(CCNApplicationAppearanceLight), @(CCNApplicationAppearanceDark), @(CCNApplicationAppearanceAuto) ];
    let titles = @[
        NSLocalizedString(@"Light", @"Appearance choice"),
        NSLocalizedString(@"Dark", @"Appearance choice"),
        NSLocalizedString(@"Auto", @"Appearance choice, follows the system setting")
    ];

    let options = NSMutableArray.new;
    let columns = NSMutableArray.new;

    @weakify(self);
    for (NSInteger index = 0; index < appearances.count; index++) {
        let appearance = (CCNApplicationAppearance)[appearances[index] integerValue];

        let option = [CCNAppearanceOption optionForAppearance:appearance];
        option.selectionHandler = ^(CCNApplicationAppearance chosenAppearance) {
            @strongify(self);
            [self chooseAppearance:chosenAppearance];
        };
        [options addObject:option];

        let label = NSTextField.podliveLabel;
        label.font = [NSFont systemFontOfSize:NSFont.smallSystemFontSize];
        label.alignment = NSTextAlignmentCenter;
        label.stringValue = titles[index];

        let column = [NSStackView stackViewWithViews:@[ option, label ]];
        column.orientation = NSUserInterfaceLayoutOrientationVertical;
        column.spacing = kLabelSpacing;
        [columns addObject:column];
    }

    self.appearanceOptions = [NSArray arrayWithArray:options];

    let picker = [NSStackView stackViewWithViews:columns];
    picker.orientation = NSUserInterfaceLayoutOrientationHorizontal;
    picker.alignment = NSLayoutAttributeTop;
    picker.spacing = kOptionSpacing;

    [self.settingsGrid addRowWithViews:@[
        [CCNPreferencesBase settingsLabelWithString:NSLocalizedString(@"Appearance", @"Appearance Selector Label")],
        picker
    ]];

    // Under the picker rather than beside it, because it belongs to the same setting: both say how the
    // app looks. The empty cell keeps it out of the label column.
    let desaturationCheckbox = [NSButton checkboxWithTitle:NSLocalizedString(@"Greyscale whilst the window is inactive", @"Appearance Checkbox")
                                                    target:self
                                                    action:@selector(toggleDesaturation:)];
    desaturationCheckbox.translatesAutoresizingMaskIntoConstraints = NO;
    self.desaturationCheckbox = desaturationCheckbox;

    let desaturationRow = [self.settingsGrid addRowWithViews:@[ NSGridCell.emptyContentView, desaturationCheckbox ]];

    // A checkbox belonging to the picture above it still needs to stand clear of it, and the row spacing
    // the grid uses between separate settings is not enough for that.
    desaturationRow.topPadding = kAppearanceCheckboxTopPadding;

    [self updateSelection];
}

// MARK: - Actions

- (void)chooseAppearance:(CCNApplicationAppearance)appearance {
    NSAppearance.applicationAppearance = appearance;

    [self updateSelection];
}

- (void)toggleDesaturation:(NSButton *)sender {
    NSUserDefaults.standardUserDefaults.desaturatesWhenWindowIsInactive = (sender.state == NSControlStateValueOn);
}

- (void)updateSelection {
    let chosenAppearance = NSAppearance.applicationAppearance;
    for (CCNAppearanceOption *theOption in self.appearanceOptions) {
        theOption.selected = (theOption.appearanceMode == chosenAppearance);
    }

    self.desaturationCheckbox.state = (NSUserDefaults.standardUserDefaults.desaturatesWhenWindowIsInactive
                                       ? NSControlStateValueOn
                                       : NSControlStateValueOff);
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
