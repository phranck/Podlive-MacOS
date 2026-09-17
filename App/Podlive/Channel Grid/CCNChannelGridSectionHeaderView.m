//
//  Created by Frank Gregor on 03/03/2017.
//  Copyright © 2017 cocoa:naut. All rights reserved.
//

#import "CCNChannelGridSectionHeaderView.h"
#import "NSColor+Podlive.h"
#import "NSFont+Podlive.h"
#import "NSTextField+Tools.h"

@interface CCNChannelGridSectionHeaderView ()
@property (nonatomic, strong) NSTextField *titleTextField;
@end

@implementation CCNChannelGridSectionHeaderView

- (instancetype)initWithFrame:(NSRect)frame {
    self = [super initWithFrame:frame];
    if (!self) return nil;

    _headerSection = CCNChannelSectionLive;

    [self setupUI];
    [self setupConstraints];
    [self updateUI];

    return self;
}

- (void)setupUI {
    let titleTextField = NSTextField.podliveLabel;
    titleTextField.font = [NSFont fontWithName:NSFont.podliveMediumFontName size:16.0];
    titleTextField.alignment = NSTextAlignmentLeft;
    titleTextField.textColor = NSColor.secondaryLabelColor;
    self.titleTextField = titleTextField;
    [self addSubview:self.titleTextField];
}

// MARK: - Auto Layout

- (void)setupConstraints {
    [NSLayoutConstraint activateConstraints:@[
        [self.titleTextField.leftAnchor constraintEqualToAnchor:self.leftAnchor constant:kOuterEdgeMargin/2],
        [self.titleTextField.centerYAnchor constraintEqualToAnchor:self.centerYAnchor constant:-2],
    ]];
}

// MARK: - Helper

- (void)updateUI {
    // The header reads "3 LIVE STREAMS". Word order differs between languages, so the count, the
    // state and the noun go into the format string rather than being joined here.
    let format = (self.headerSection == CCNChannelSectionLive
                  ? (self.numberOfStreams == 1
                     ? NSLocalizedString(@"%@ live stream", @"Grid Section Header, singular")
                     : NSLocalizedString(@"%@ live streams", @"Grid Section Header, plural"))
                  : (self.numberOfStreams == 1
                     ? NSLocalizedString(@"%@ stream", @"Grid Section Header, singular")
                     : NSLocalizedString(@"%@ streams", @"Grid Section Header, plural")));

    self.titleTextField.stringValue = [[NSString stringWithFormat:format, @(self.numberOfStreams)] uppercaseString];
}

// MARK: - Custom Accessors

- (void)setNumberOfStreams:(NSInteger)numberOfStreams {
    _numberOfStreams = numberOfStreams;
    [self updateUI];
}

- (void)setHeaderSection:(CCNHeaderType)headerSection {
    _headerSection = headerSection;
    [self updateUI];
}

// MARK: - NSView

// The title follows the secondary label colour, which changes with the appearance.
- (void)drawRect:(NSRect)dirtyRect {
    self.titleTextField.textColor = NSColor.secondaryLabelColor;
}

@end
