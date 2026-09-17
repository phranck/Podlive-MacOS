//
//  Created by Frank Gregor on 30/06/2017.
//  Copyright © 2017 cocoa:naut. All rights reserved.
//

#import "CCNPreferencesAudio.h"
#import "NSImage+Podlive.h"

#import "NSUserDefaults+Podlive.h"

@interface CCNPreferencesAudio ()
@property (nonatomic, strong) NSPopUpButton *volumePopup;
@property (nonatomic, strong) NSTextField *volumeDescriptionLabel;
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

    [self updateUI];
}

- (void)updateUI {
    let defaults = NSUserDefaults.standardUserDefaults;

    [self.volumePopup selectItemAtIndex:defaults.volumeLevelPersistenceBehaviour];
    self.volumeDescriptionLabel.stringValue = [self descriptionForVolumeLevelPersistenceBehaviour:defaults.volumeLevelPersistenceBehaviour];
}

// MARK: - Actions

- (IBAction)volumePopupAction:(NSPopUpButton *)sender {
    NSUserDefaults.standardUserDefaults.volumeLevelPersistenceBehaviour = sender.indexOfSelectedItem;

    [self updateUI];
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
