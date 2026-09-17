//
//  Created by Frank Gregor on 30/06/2017.
//  Copyright © 2017 cocoa:naut. All rights reserved.
//

#import "CCNPreferencesSync.h"
#import "NSApplication+Tools.h"
#import "NSButton+Tools.h"
#import "NSImage+Podlive.h"

static const CGFloat kButtonRowSpacing = 8.0;

@interface CCNPreferencesSync ()
@property (nonatomic, strong) NSTextField *loggedInUsername;
@property (nonatomic, strong) NSTextField *forgotPasswordLabel;
@end

@implementation CCNPreferencesSync

- (instancetype)init {
    self = [super init];
    if (!self) return nil;

    self.preferencesId = CCNPreferencesIdSync;

    return self;
}

- (void)viewDidLoad {
    [super viewDidLoad];

    [self setupUI];
}

- (void)setupUI {
    let userManager = CCNUserManager.sharedManager;

    let usernameLabel = [CCNPreferencesBase settingsLabelWithString:
                         [NSString stringWithFormat:NSLocalizedString(@"%@ Username:", @""), NSApplication.applicationName]];

    let loggedInUsername = [CCNPreferencesBase settingsDescriptionWithString:
                            (userManager.userIsAuthenticated
                             ? userManager.userEmail
                             : NSLocalizedString(@"Not Logged In", @"Username Label"))];
    self.loggedInUsername = loggedInUsername;

    [self.settingsGrid addRowWithViews:@[ usernameLabel, loggedInUsername ]];


    let statusDescription = [CCNPreferencesBase settingsDescriptionWithString:
                             NSLocalizedString(@"PREF_LOGIN_STATUS_DESCRIPTION", @"")];
    [self.settingsGrid addRowWithViews:@[ NSGridCell.emptyContentView, statusDescription ]];


    let loginButton = [NSButton buttonWithTitle:NSLocalizedString(@"Log In...", @"Button Title") actionHandler:nil];
    loginButton.target = self;
    loginButton.action = @selector(loginButtonAction:);

    let signupButton = [NSButton buttonWithTitle:NSLocalizedString(@"Signup...", @"Button Title") actionHandler:nil];
    signupButton.target = self;
    signupButton.action = @selector(signupButtonAction:);

    [self.settingsGrid addRowWithViews:@[
        NSGridCell.emptyContentView,
        [self buttonRowWithViews:@[ loginButton, signupButton ]]
    ]];


    let forgotPasswordLabel = [CCNPreferencesBase settingsDescriptionWithString:
                               (userManager.userIsAuthenticated
                                ? NSLocalizedString(@"I forgot my password", nil)
                                : NSLocalizedString(@"I have an account, but forgot my password", nil))];
    self.forgotPasswordLabel = forgotPasswordLabel;

    let forgotPasswordButton = [NSButton buttonWithTitle:NSLocalizedString(@"Reset Password...", @"Button Title") actionHandler:nil];
    forgotPasswordButton.target = self;
    forgotPasswordButton.action = @selector(forgotPasswordButtonAction:);

    [self.settingsGrid addRowWithViews:@[ NSGridCell.emptyContentView, forgotPasswordLabel ]];
    [self.settingsGrid addRowWithViews:@[ NSGridCell.emptyContentView, [self buttonRowWithViews:@[ forgotPasswordButton ]] ]];
}

// A grid cell holds one view, so buttons that belong side by side travel as a row.
- (NSStackView *)buttonRowWithViews:(NSArray<NSView *> *)views {
    let buttonRow = [NSStackView stackViewWithViews:views];
    buttonRow.orientation = NSUserInterfaceLayoutOrientationHorizontal;
    buttonRow.spacing = kButtonRowSpacing;

    return buttonRow;
}

// MARK: - Actions

// Sync has no backend behind it yet, so the buttons are present and do nothing. The pane is left out
// of the preferences window in CCNApplicationViewController for that reason.

- (IBAction)loginButtonAction:(NSButton *)sender {
}

- (IBAction)signupButtonAction:(NSButton *)sender {
}

- (IBAction)forgotPasswordButtonAction:(NSButton *)sender {
}

// MARK: - CCNPreferencesWindowControllerProtocol

- (NSString *)preferenceIdentifier  { return self.preferencesIdentifier; }
- (NSString *)preferenceTitle       { return NSLocalizedString(@"Sync", @"Preferences ViewController Title"); }

- (NSImage *)preferenceIcon {
    return [NSImage hierarchicalSymbolNamed:@"arrow.triangle.2.circlepath"
                                  pointSize:kCCNToolbarSymbolPointSize
                                description:NSLocalizedString(@"Sync settings", @"Preferences toolbar symbol")];
}

@end
