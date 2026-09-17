//
//  Created by Frank Gregor on 03/03/2017.
//  Copyright © 2017 cocoa:naut. All rights reserved.
//

#import "CCNChannelGridSectionHeaderView.h"
#import "NSColor+Podlive.h"
#import "NSFont+Podlive.h"
#import "NSImage+Tools.h"
#import "NSImageView+Podlive.h"
#import "NSTextField+Tools.h"

static const CGFloat kPlaceholderIconEdgeLength = 56.0;
static const NSTimeInterval kCrossfadeDuration = 0.25;

@interface CCNChannelGridSectionHeaderView ()
@property (nonatomic, strong) NSTextField *titleTextField;
@property (nonatomic, strong) NSImageView *placeholderIcon;
@property (nonatomic, strong) NSTextField *placeholderTextField;
@property (nonatomic, strong) NSImage *placeholderIconSourceImage;
@end

@implementation CCNChannelGridSectionHeaderView

- (instancetype)initWithFrame:(NSRect)frame {
    self = [super initWithFrame:frame];
    if (!self) return nil;

    _headerSection = CCNChannelSectionLive;

    // The placeholder is taller than the header is whilst the count is showing, so what hangs over
    // the edge whilst it fades is cut off rather than drawn across the grid.
    self.wantsLayer = YES;
    self.layer.masksToBounds = YES;

    [self setupUI];
    [self setupConstraints];
    [self updateUI];

    return self;
}

- (void)setupUI {
    let titleTextField = NSTextField.podliveLabel;
    titleTextField.font = [NSFont fontWithName:NSFont.podliveMediumFontName size:16.0];
    titleTextField.alignment = NSTextAlignmentLeft;
    titleTextField.textColor = NSColor.gridSectionHeaderTextColor;
    self.titleTextField = titleTextField;
    [self addSubview:self.titleTextField];


    // +imageNamed: hands out a shared instance, so the resize below would reach every other user of
    // that asset. The untinted copy is also what the appearance update re-tints from, because tinting
    // what is already on screen stacks one tint on the next.
    NSImage *iconSourceImage = [[NSImage imageNamed:@"no-live-stream"] copy];
    iconSourceImage.size = NSMakeSize(kPlaceholderIconEdgeLength, kPlaceholderIconEdgeLength);
    self.placeholderIconSourceImage = iconSourceImage;

    self.placeholderIcon = NSImageView.podliveRoundedImageView;
    self.placeholderIcon.image = [iconSourceImage imageTintedWithColor:NSColor.controlTextColor];
    self.placeholderIcon.alphaValue = 0.0;
    [self addSubview:self.placeholderIcon];


    let placeholderTextField = NSTextField.podliveLabel;
    placeholderTextField.maximumNumberOfLines = 2;
    placeholderTextField.alignment = NSTextAlignmentCenter;
    placeholderTextField.font = [NSFont fontWithName:NSFont.podliveRegularFontName size:20.0];
    placeholderTextField.alphaValue = 0.0;
    self.placeholderTextField = placeholderTextField;
    [self addSubview:self.placeholderTextField];
}

// MARK: - Auto Layout

// Both arrangements stay laid out at all times and only their opacity changes, which is what lets one
// fade into the other. The placeholder overflows the shorter header whilst the count is showing, and
// the layer clips that away.
- (void)setupConstraints {
    [NSLayoutConstraint activateConstraints:@[
        [self.titleTextField.leftAnchor constraintEqualToAnchor:self.leftAnchor constant:kOuterEdgeMargin/2],
        [self.titleTextField.centerYAnchor constraintEqualToAnchor:self.centerYAnchor constant:-2],

        [self.placeholderIcon.centerXAnchor constraintEqualToAnchor:self.centerXAnchor],
        [self.placeholderIcon.centerYAnchor constraintEqualToAnchor:self.centerYAnchor constant:-kPlaceholderIconEdgeLength/4],

        [self.placeholderTextField.centerXAnchor constraintEqualToAnchor:self.centerXAnchor],
        [self.placeholderTextField.topAnchor constraintEqualToAnchor:self.placeholderIcon.bottomAnchor],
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
                     ? NSLocalizedString(@"%@ offline stream", @"Grid Section Header, singular")
                     : NSLocalizedString(@"%@ offline streams", @"Grid Section Header, plural")));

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

- (void)setPlaceholderText:(NSString *)placeholderText {
    let showsPlaceholder = (placeholderText.length > 0);
    let wasShowingPlaceholder = (_placeholderText.length > 0);

    _placeholderText = [placeholderText copy];
    self.placeholderTextField.stringValue = (_placeholderText ?: @"");

    if (showsPlaceholder == wasShowingPlaceholder) {
        return;
    }

    [NSAnimationContext runAnimationGroup:^(NSAnimationContext *context) {
        context.duration = kCrossfadeDuration;
        context.timingFunction = [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseInEaseOut];

        self.placeholderIcon.animator.alphaValue = (showsPlaceholder ? 1.0 : 0.0);
        self.placeholderTextField.animator.alphaValue = (showsPlaceholder ? 1.0 : 0.0);
        self.titleTextField.animator.alphaValue = (showsPlaceholder ? 0.0 : 1.0);

    } completionHandler:nil];
}

// MARK: - NSView

// Text and icon follow the control text colour, which changes with the appearance.
- (void)drawRect:(NSRect)dirtyRect {
    self.titleTextField.textColor = NSColor.gridSectionHeaderTextColor;
    self.placeholderTextField.textColor = NSColor.controlTextColor;
    self.placeholderIcon.image = [self.placeholderIconSourceImage imageTintedWithColor:NSColor.controlTextColor];
}

@end
