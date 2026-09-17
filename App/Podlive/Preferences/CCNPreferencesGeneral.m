//
//  Created by Frank Gregor on 04/03/2017.
//  Copyright © 2017 cocoa:naut. All rights reserved.
//

#import "CCNPreferencesGeneral.h"
#import "NSAppearance+Podlive.h"

@interface CCNPreferencesGeneral ()
@property (nonatomic, strong) NSPopUpButton *applicationAppearancePopup;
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
    let appearancePopup = NSPopUpButton.new;
    appearancePopup.translatesAutoresizingMaskIntoConstraints = NO;
    [appearancePopup addItemsWithTitles:@[
        NSLocalizedString(@"Aqua Theme", @"Application Theme"),
        NSLocalizedString(@"Dark Theme", @"Application Theme")
    ]];
    appearancePopup.target = self;
    appearancePopup.action = @selector(appearancePopupAction:);
    [appearancePopup selectItemAtIndex:NSAppearance.applicationAppearance];
    self.applicationAppearancePopup = appearancePopup;

    [self.settingsGrid addRowWithViews:@[
        [CCNPreferencesBase settingsLabelWithString:NSLocalizedString(@"Set Application Theme to", @"Application Theme Selector Label")],
        appearancePopup
    ]];
}

// MARK: - Actions

// Every window takes the new appearance, including this one and any sheet that is open, because a
// window keeps whatever appearance it was given until it is told otherwise.
- (IBAction)appearancePopupAction:(NSPopUpButton *)sender {
    [NSAppearance setApplicationAppearance:sender.indexOfSelectedItem];

    for (NSWindow *theWindow in NSApp.windows) {
        [NSAppearance setApplicationAppearanceName:NSAppearance.applicationAppearanceName forWindow:theWindow];
    }
}

// MARK: - CCNPreferencesWindowControllerProtocol

- (NSString *)preferenceIdentifier  { return self.preferencesIdentifier; }
- (NSString *)preferenceTitle       { return NSLocalizedString(@"General", @"Preferences ViewController Title"); }

- (NSImage *)preferenceIcon {
    let image = [NSImage imageNamed:@"prefs-general"];
    [image setTemplate:YES];
    return image;
}

@end
