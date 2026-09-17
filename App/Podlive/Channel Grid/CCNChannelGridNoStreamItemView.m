//
//  Created by Frank Gregor on 13.12.17.
//  Copyright © 2017 cocoa:naut. All rights reserved.
//

#import "CCNChannelGridNoStreamItemView.h"
#import "NSFont+Podlive.h"
#import "NSImage+Tools.h"
#import "NSImageView+Podlive.h"
#import "NSTextField+Tools.h"

static const NSEdgeInsets kContainerEdgeInsets = {8.0, 8.0, 0.0, 8.0};
static const CGFloat kIconEdgeLength = 56.0;

@interface CCNChannelGridNoStreamItemView()
@property (nonatomic, strong) NSView *container;
@property (nonatomic, strong) NSTextField *textField;
@property (nonatomic, strong) NSImageView *icon;
@property (nonatomic, strong) NSImage *iconSourceImage;
@end

@implementation CCNChannelGridNoStreamItemView

- (instancetype)initWithFrame:(NSRect)frame {
    self = [super initWithFrame:frame];
    if (!self) return nil;

    self.wantsLayer = YES;
    self.translatesAutoresizingMaskIntoConstraints = NO;

    [self setupUI];
    [self setupConstraints];

    return self;
}

- (void)setupUI {
    // Nothing but a box to hold the icon and the label against the window's own background. The
    // placeholder stands where podcasts would be, so a panel of its own would read as an element
    // rather than as the absence of one.
    let container = NSView.new;
    container.translatesAutoresizingMaskIntoConstraints = NO;
    self.container = container;
    [self addSubview:self.container];


    // +imageNamed: hands out a shared instance, so the resize below would reach every other user of
    // that asset. The untinted copy is also what -drawRect: re-tints from, because tinting what is
    // already on screen stacks one tint on the next.
    NSImage *iconSourceImage = [[NSImage imageNamed:@"no-live-stream"] copy];
    iconSourceImage.size = NSMakeSize(kIconEdgeLength, kIconEdgeLength);
    self.iconSourceImage = iconSourceImage;

    self.icon = NSImageView.podliveRoundedImageView;
    self.icon.image = [iconSourceImage imageTintedWithColor:NSColor.controlTextColor];
    [self.container addSubview:self.icon];


    let textField = NSTextField.podliveLabel;
    textField.maximumNumberOfLines = 2;
    textField.font = [NSFont fontWithName:NSFont.podliveRegularFontName size:20.0];
    self.textField = textField;
    [self.container addSubview:self.textField];
}

// MARK: - Auto Layout

- (void)setupConstraints {
    var constraints = NSMutableArray.new;

    [constraints addObjectsFromArray:@[
        [self.container.topAnchor constraintEqualToAnchor:self.container.superview.topAnchor constant:kContainerEdgeInsets.top],
        [self.container.bottomAnchor constraintEqualToAnchor:self.container.superview.bottomAnchor constant:-kContainerEdgeInsets.bottom],
        [self.container.leftAnchor constraintEqualToAnchor:self.container.superview.leftAnchor constant:kContainerEdgeInsets.left],
        [self.container.rightAnchor constraintEqualToAnchor:self.container.superview.rightAnchor constant:-kContainerEdgeInsets.right],

        [self.icon.centerXAnchor constraintEqualToAnchor:self.icon.superview.centerXAnchor],
        [self.icon.centerYAnchor constraintEqualToAnchor:self.icon.superview.centerYAnchor constant:-self.icon.image.size.height/4],

        [self.textField.centerXAnchor constraintEqualToAnchor:self.textField.superview.centerXAnchor],
        [self.textField.topAnchor constraintEqualToAnchor:self.icon.bottomAnchor]
    ]];

    [NSLayoutConstraint activateConstraints:constraints];
    constraints = nil;
}

// MARK: - Custom Accessors

- (void)setLabelText:(NSString *)labelText {
    _labelText = labelText;
    self.textField.stringValue = labelText;
}

// MARK: - NSView

// Text and icon follow the control text colour, which changes with the appearance.
- (void)drawRect:(NSRect)dirtyRect {
    self.textField.textColor = NSColor.controlTextColor;
    self.icon.image = [self.iconSourceImage imageTintedWithColor:NSColor.controlTextColor];
}

@end
