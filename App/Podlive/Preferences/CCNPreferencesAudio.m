//
//  Created by Frank Gregor on 30/06/2017.
//  Copyright © 2017 cocoa:naut. All rights reserved.
//

#import "CCNPreferencesAudio.h"
#import "CCNNotificationSound.h"
#import "NSImage+Podlive.h"

#import "NSUserDefaults+Podlive.h"

// What the play button beside the sound list shows. Drawn at the size a push button of this height
// carries a symbol at, so the button reads as one of the system's own.
static const CGFloat kPreviewSymbolPointSize = 12.0;

@interface CCNPreferencesAudio ()
@property (nonatomic, strong) NSPopUpButton *volumePopup;
@property (nonatomic, strong) NSTextField *volumeDescriptionLabel;
@property (nonatomic, strong) NSPopUpButton *notificationSoundPopup;
@property (nonatomic, strong) NSButton *spectrumCheckbox;
@end

@implementation CCNPreferencesAudio

- (instancetype)init {
    self = [super init];
    if (!self) return nil;

    self.preferencesId = CCNPreferencesIdAudio;

    return self;
}

- (void)viewDidLoad {
    [super viewDidLoad];

    [self setupUI];
}

- (void)setupUI {
    let volumePopup = NSPopUpButton.new;
    volumePopup.translatesAutoresizingMaskIntoConstraints = NO;
    [volumePopup addItemsWithTitles:@[
        NSLocalizedString(@"Globally", @"Volume Level Selector Item"),
        NSLocalizedString(@"Per Podcast", @"Volume Level Selector Item")
    ]];
    volumePopup.target = self;
    volumePopup.action = @selector(volumePopupAction:);
    self.volumePopup = volumePopup;

    [self.settingsGrid addRowWithViews:@[
        [CCNPreferencesBase settingsLabelWithString:NSLocalizedString(@"Save Volume Level", @"Volume Level Selector Label")],
        volumePopup
    ]];


    // The description sits under the popup rather than beside it, so the empty cell keeps it out of the
    // label column.
    let volumeDescriptionLabel = [CCNPreferencesBase settingsDescriptionWithString:@""];
    self.volumeDescriptionLabel = volumeDescriptionLabel;

    [self.settingsGrid addRowWithViews:@[ NSGridCell.emptyContentView, volumeDescriptionLabel ]];

    // What is chosen here is played by Podlive itself, in -playChosenSoundUnlessTheSystemDoes:, because
    // macOS plays one alert sound for every notification on the machine and ignores the sound a push
    // names. That leaves the choice silent whilst Podlive is not running. Issue #16 holds what was
    // measured, and on iOS the same feature works as documented.
    [self addNotificationSoundRow];

    [self addSpectrumRow];

    [self updateUI];
}

// What the player draws beside the cover art whilst something is playing. Switching it off stops the
// measuring as well as the drawing.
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
}

// The list and the button that plays what is listed sit in one cell, because the grid gives a row one
// cell per column and these two belong to the same setting.
- (void)addNotificationSoundRow {
    let soundPopup = NSPopUpButton.new;
    soundPopup.translatesAutoresizingMaskIntoConstraints = NO;

    for (CCNNotificationSound *sound in CCNNotificationSound.availableSounds) {
        [soundPopup addItemWithTitle:sound.name];
    }

    soundPopup.target = self;
    soundPopup.action = @selector(notificationSoundPopupAction:);
    self.notificationSoundPopup = soundPopup;

    let previewButton = [NSButton buttonWithImage:self.previewSymbol target:self action:@selector(previewNotificationSoundAction:)];
    previewButton.translatesAutoresizingMaskIntoConstraints = NO;
    previewButton.bezelStyle = NSBezelStyleRounded;
    previewButton.toolTip = NSLocalizedString(@"Play the selected sound", @"Prefs: Notification Sound Preview");

    let soundRow = [NSStackView stackViewWithViews:@[ soundPopup, previewButton ]];
    soundRow.orientation = NSUserInterfaceLayoutOrientationHorizontal;
    soundRow.alignment = NSLayoutAttributeCenterY;
    soundRow.spacing = kCCNSettingsControlSpacing;

    [self.settingsGrid addRowWithViews:@[
        [CCNPreferencesBase settingsLabelWithString:NSLocalizedString(@"Notification Sound", @"Notification Sound Selector Label")],
        soundRow
    ]];

    [self.settingsGrid addRowWithViews:@[
        NSGridCell.emptyContentView,
        [CCNPreferencesBase settingsDescriptionWithString:NSLocalizedString(@"This is what Podlive plays when a podcast you follow goes live.", @"Prefs: Notification Sound Description")]
    ]];
}

// A template image rather than one of the app's own coloured symbols, so the button greys out when it
// is disabled and inverts whilst it is held, as every other button in the settings does.
- (NSImage *)previewSymbol {
    let symbol = [NSImage imageWithSystemSymbolName:@"play.fill"
                           accessibilityDescription:NSLocalizedString(@"Play the selected sound", @"Prefs: Notification Sound Preview")];

    return [symbol imageWithSymbolConfiguration:[NSImageSymbolConfiguration configurationWithPointSize:kPreviewSymbolPointSize
                                                                                                weight:NSFontWeightRegular]];
}

- (void)updateUI {
    let defaults = NSUserDefaults.standardUserDefaults;

    [self.volumePopup selectItemAtIndex:defaults.volumeLevelPersistenceBehaviour];
    self.volumeDescriptionLabel.stringValue = [self descriptionForVolumeLevelPersistenceBehaviour:defaults.volumeLevelPersistenceBehaviour];

    // Nil whilst the row above is commented out, and messaging nil is no error.
    [self.notificationSoundPopup selectItemAtIndex:[CCNNotificationSound.availableSounds indexOfObject:CCNNotificationSound.selectedSound]];

    self.spectrumCheckbox.state = (defaults.showsSpectrumAnalyzer ? NSControlStateValueOn : NSControlStateValueOff);
}

// MARK: - Actions

- (IBAction)volumePopupAction:(NSPopUpButton *)sender {
    NSUserDefaults.standardUserDefaults.volumeLevelPersistenceBehaviour = sender.indexOfSelectedItem;

    [self updateUI];
}

// Choosing one stores it straight away. There is no other moment at which this pane is finished with.
- (IBAction)notificationSoundPopupAction:(NSPopUpButton *)sender {
    CCNNotificationSound.selectedSound = CCNNotificationSound.availableSounds[sender.indexOfSelectedItem];
}

- (IBAction)toggleSpectrum:(NSButton *)sender {
    NSUserDefaults.standardUserDefaults.showsSpectrumAnalyzer = (sender.state == NSControlStateValueOn);
}

- (IBAction)previewNotificationSoundAction:(NSButton *)sender {
    [CCNNotificationSound.availableSounds[self.notificationSoundPopup.indexOfSelectedItem] play];
}

// MARK: - Helper

- (NSString *)descriptionForVolumeLevelPersistenceBehaviour:(CCNPlayerVolumeLevelPersistenceBehaviour)behaviour {
    switch (behaviour) {
        case CCNPlayerVolumeLevelPersistenceBehaviourGlobal:
            return NSLocalizedString(@"The current volume level will be saved globally for all channels.", @"Prefs: Volume Level Description");

        case CCNPlayerVolumeLevelPersistenceBehaviourPerChannel:
            return NSLocalizedString(@"The current volume level of a streaming channel will be saved separately for this channel only.\n\nSwitching to another streaming channel adjusts the volume level automatically.", @"Prefs: Volume Level Description");
    }
}

// MARK: - CCNPreferencesWindowControllerProtocol

- (NSString *)preferenceIdentifier  { return self.preferencesIdentifier; }
- (NSString *)preferenceTitle       { return NSLocalizedString(@"Audio", @"Preferences ViewController Title"); }

- (NSImage *)preferenceIcon {
    return [NSImage hierarchicalSymbolNamed:@"speaker.wave.2"
                                  pointSize:kCCNToolbarSymbolPointSize
                                description:NSLocalizedString(@"Audio settings", @"Preferences toolbar symbol")];
}

@end
