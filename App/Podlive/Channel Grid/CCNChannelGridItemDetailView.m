//
//  Created by Frank Gregor on 20/03/2017.
//  Copyright © 2017 cocoa:naut. All rights reserved.
//

@import Carbon;

#import "CCNChannelGridItemDetailView.h"
#import "CCNChannelGridItem.h"
#import "CCNChannel.h"
#import "CCNChannelGridFlowLayout.h"

#import "NSButton+Tools.h"
#import "NSColor+Podlive.h"
#import "NSFont+Podlive.h"
#import "NSImage+Podlive.h"
#import "NSImage+Tools.h"
#import "NSImageView+Podlive.h"
#import "NSTextField+Tools.h"


static const CGFloat kCCNChannelGridItemArrowHeight = 11.0;
static const CGFloat kCCNChannelGridItemArrowWidth = 42.0;



@interface CCNChannelGridItemDetailView ()
@property (nonatomic, strong) NSView *container;
@property (nonatomic, readonly) NSEdgeInsets containerEdgeInset;
@property (nonatomic, readonly) CGFloat containerHeight;
@property (nonatomic, readonly) NSSize arrowSize;

@property (nonatomic, strong) NSImageView *coverart;
@property (nonatomic, strong) NSTextField *title;
@property (nonatomic, strong) NSTextField *author;
@property (nonatomic, strong) NSTextField *channelDescriptionLabel;
@property (nonatomic, strong) NSButton *websiteButton;
@property (nonatomic, strong) NSButton *twitterButton;
@property (nonatomic, strong) NSButton *chatButton;
@property (nonatomic, readonly) CGFloat imageEdgeLength;
@end

@implementation CCNChannelGridItemDetailView

- (BOOL)performKeyEquivalent:(NSEvent *)event {
    if (event.keyCode == kVK_Escape) {
        if ([self.delegate respondsToSelector:@selector(gridItemDetailViewShouldClose:)]) {
            [self.delegate gridItemDetailViewShouldClose:self];
        }
        return YES;
    }

    return [super performKeyEquivalent:event];
}

- (void)dealloc {
    CCNLogInfo(@"dealloc");

    [self unbind:CCNSelectedItemFrameKeyPath];

    _channel = nil;
}

- (void)prepareForReuse {
    [super prepareForReuse];

    // CCNChannelGridViewController binds this view to the layout every time it hands one out, and the
    // binding keeps the layout observing a view that is on its way back into the reuse pool.
    [self unbind:CCNSelectedItemFrameKeyPath];

    [self.coverart removeFromSuperview];
    self.coverart = nil;

    [self.title removeFromSuperview];
    self.title = nil;

    [self.author removeFromSuperview];
    self.author = nil;

    [self.channelDescriptionLabel removeFromSuperview];
    self.channelDescriptionLabel = nil;

    [self.websiteButton removeFromSuperview];
    self.websiteButton = nil;

    [self.twitterButton removeFromSuperview];
    self.twitterButton = nil;

    [self.chatButton removeFromSuperview];
    self.chatButton = nil;

    [self.container removeFromSuperview];
    self.container = nil;

    self.delegate = nil;
    self.selectedItemFrame = NSZeroRect;
}

- (void)setupUI {
    @weakify(self);

    // The layout animates this view's height between zero and kDetailViewExpandedHeight whilst its
    // top edge stays put under the selected row. The contents keep their full height and ride the
    // bottom edge, so everything above the top edge has to be cut off rather than drawn over the row.
    self.layer.masksToBounds = YES;

    let container = NSView.new;
    container.translatesAutoresizingMaskIntoConstraints = NO;
    self.container = container;
    [self addSubview:self.container];


    self.coverart = NSImageView.podliveRoundedImageView;
    [self.container addSubview:self.coverart];

    [self.coverart setImageFromURL:self.channel.coverartThumbnail200URL
                       placeholder:NSImage.channelPlaceholder
                          animated:NO];


    let title = [self defaultTextField];
    title.font = [NSFont fontWithName:NSFont.podliveBoldFontName size:26.0];
    title.textColor = NSColor.gridItemDetailTextColor;
    title.stringValue = self.channel.name;
    title.lineBreakMode = NSLineBreakByTruncatingMiddle;
    [title sizeToFit];
    self.title = title;
    [self.container addSubview:self.title];


    if (self.channel.creator && ![self.channel.creator isEqual:[NSNull null]]) {
        let author = [self defaultTextField];
        author.font = [NSFont fontWithName:NSFont.podliveRegularFontName size:13.0];
        author.textColor = NSColor.disabledControlTextColor;
        author.stringValue = [self.channel.creator copy];
        author.cell.wraps = YES;
        author.lineBreakMode = NSLineBreakByTruncatingTail;
        [author sizeToFit];
        self.author = author;
        [self.container addSubview:self.author];
    }


    if (self.channel.channelDescription) {
        let channelDescriptionLabel = [self defaultTextField];
        channelDescriptionLabel.font = [NSFont fontWithName:NSFont.podliveRegularFontName size:16.0];
        channelDescriptionLabel.textColor = NSColor.gridItemDetailTextColor;
        channelDescriptionLabel.stringValue = [self.channel.channelDescription copy];
        channelDescriptionLabel.usesSingleLineMode = NO;
        channelDescriptionLabel.maximumNumberOfLines = 7;
        [channelDescriptionLabel sizeToFit];
        self.channelDescriptionLabel = channelDescriptionLabel;
        [self.container addSubview:self.channelDescriptionLabel];
    }


    if (self.channel.websiteURL) {
        let websiteButton = [self defaultButtonWithImageName:@"detail-website"];
        websiteButton.actionHandler = ^(NSButton *actionButton) {
            @strongify(self);
            [NSWorkspace.sharedWorkspace openURL:self.channel.websiteURL];
        };
        self.websiteButton = websiteButton;
        [self.container addSubview:self.websiteButton];
    }


    if (self.channel.twitterURL) {
        let twitterButton = [self defaultButtonWithImageName:@"detail-twitter"];
        twitterButton.actionHandler = ^(NSButton *actionButton) {
            @strongify(self);
            [NSWorkspace.sharedWorkspace openURL:self.channel.twitterURL];
        };
        self.twitterButton = twitterButton;
        [self.container addSubview:self.twitterButton];
    }


    if (self.channel.chatURL) {
        let chatButton = [self defaultButtonWithImageName:@"detail-chat"];
        chatButton.actionHandler = ^(NSButton *actionButton) {
            @strongify(self);
            [NSWorkspace.sharedWorkspace openURL:self.channel.chatURL];
        };
        self.chatButton = chatButton;
        [self.container addSubview:self.chatButton];
    }
}

- (void)setupConstraints {
    var constraints = NSMutableArray.new;

    [constraints addObjectsFromArray:@[
        // Pinned to the bottom edge at its full height rather than stretched between both edges. The
        // bottom edge is the one the animation moves, so the contents travel with it at their proper
        // size and disappear behind the top edge instead of being squashed flat.
        [self.container.bottomAnchor constraintEqualToAnchor:self.bottomAnchor],
        [self.container.heightAnchor constraintEqualToConstant:self.containerHeight],
        [self.container.leftAnchor constraintEqualToAnchor:self.leftAnchor],
        [self.container.rightAnchor constraintEqualToAnchor:self.rightAnchor],

        [self.coverart.centerYAnchor constraintEqualToAnchor:self.coverart.superview.centerYAnchor],
        [self.coverart.leftAnchor constraintEqualToAnchor:self.coverart.superview.leftAnchor constant:self.containerEdgeInset.left],
        [self.coverart.heightAnchor constraintEqualToConstant:self.imageEdgeLength],
        [self.coverart.widthAnchor constraintEqualToAnchor:self.coverart.heightAnchor],

        [self.title.topAnchor constraintEqualToAnchor:self.coverart.topAnchor],
        [self.title.leftAnchor constraintEqualToAnchor:self.coverart.rightAnchor constant:kOuterEdgeMargin],
        [self.title.rightAnchor constraintEqualToAnchor:self.title.superview.rightAnchor constant:-kOuterEdgeMargin],
        [self.title.heightAnchor constraintEqualToConstant:NSHeight(self.title.frame)],
    ]];

    var leftAnchor   = self.title.leftAnchor;
    var rightAnchor  = self.coverart.rightAnchor;
    var bottomAnchor = self.title.bottomAnchor;

    if (self.author) {
        [constraints addObjectsFromArray:@[
            [self.author.leftAnchor constraintEqualToAnchor:self.title.leftAnchor],
            [self.author.topAnchor constraintEqualToAnchor:bottomAnchor constant:-kInnerEdgeMargin/2],
            [self.author.heightAnchor constraintEqualToConstant:NSHeight(self.author.frame)],
        ]];
        bottomAnchor = self.author.bottomAnchor;
    }

    if (self.channelDescriptionLabel) {
        [constraints addObjectsFromArray:@[
            [self.channelDescriptionLabel.topAnchor constraintEqualToAnchor:bottomAnchor constant:kInnerEdgeMargin],
            [self.channelDescriptionLabel.leftAnchor constraintEqualToAnchor:leftAnchor],
            [self.channelDescriptionLabel.rightAnchor constraintEqualToAnchor:self.channelDescriptionLabel.superview.rightAnchor constant:-self.containerEdgeInset.right],
        ]];
        bottomAnchor = self.channelDescriptionLabel.bottomAnchor;
    }

    if (self.websiteButton) {
        [constraints addObjectsFromArray:@[
            [self.websiteButton.leftAnchor constraintEqualToAnchor:rightAnchor constant:kOuterEdgeMargin],
            [self.websiteButton.bottomAnchor constraintEqualToAnchor:self.coverart.bottomAnchor],
            [self.websiteButton.topAnchor constraintGreaterThanOrEqualToAnchor:bottomAnchor]
        ]];
        rightAnchor = self.websiteButton.rightAnchor;
    }

    if (self.twitterButton) {
        [constraints addObjectsFromArray:@[
            [self.twitterButton.leftAnchor constraintEqualToAnchor:rightAnchor constant:kOuterEdgeMargin],
            [self.twitterButton.bottomAnchor constraintEqualToAnchor:self.coverart.bottomAnchor],
            [self.twitterButton.topAnchor constraintGreaterThanOrEqualToAnchor:bottomAnchor]
        ]];
        rightAnchor = self.twitterButton.rightAnchor;
    }

    if (self.chatButton) {
        [constraints addObjectsFromArray:@[
            [self.chatButton.leftAnchor constraintEqualToAnchor:rightAnchor constant:kOuterEdgeMargin],
            [self.chatButton.bottomAnchor constraintEqualToAnchor:self.coverart.bottomAnchor],
            [self.chatButton.topAnchor constraintGreaterThanOrEqualToAnchor:bottomAnchor]
        ]];
    }

    [NSLayoutConstraint activateConstraints:constraints];

    constraints = nil;
    rightAnchor = nil;
}

// MARK: - Custom Accessors

- (NSEdgeInsets)containerEdgeInset {
    let containerEdgeInset = NSEdgeInsetsMake(20.0, 20.0, 20.0, 20.0);
    return containerEdgeInset;
}

// What is left of the fully expanded view once the arrow has its strip at the top. The contents keep
// this height for the whole animation, which is what lets them slide rather than compress.
- (CGFloat)containerHeight {
    return kDetailViewExpandedHeight - self.arrowSize.height;
}

- (CGFloat)imageEdgeLength {
    let imageEdgeLength = self.containerHeight - (self.containerEdgeInset.top + self.containerEdgeInset.bottom);
    return imageEdgeLength;
}

- (NSSize)arrowSize {
    return NSMakeSize(kCCNChannelGridItemArrowWidth, kCCNChannelGridItemArrowHeight);
}

- (void)setChannel:(CCNChannel *)channel {
    _channel = channel;

    [self setupUI];
    [self setupConstraints];
    [self setNeedsDisplay:YES];
}

// MARK: - Helper

- (NSTextField *)defaultTextField {
    let textField = NSTextField.podliveLabel;
    textField.textColor  = NSColor.textColor;
    textField.selectable = YES;

    return textField;
}

- (NSButton *)defaultButtonWithImageName:(NSString *)imageName {
    var _image = [NSImage imageNamed:imageName];
    _image = [_image imageTintedWithColor:NSColor.gridItemDetailTextColor];
    _image.size = NSMakeSize(24.0, 24.0);

    let _button = [NSButton buttonWithImage:_image actionHandler:nil];
    _button.translatesAutoresizingMaskIntoConstraints = NO;
    _button.wantsLayer = YES;
    _button.bordered = NO;

    [_button sizeToFit];

    return _button;
}

// MARK: - NSView Drawing

- (void)drawRect:(NSRect)dirtyRect {
    let itemCenterPoint = NSMakePoint(NSMinX(self.selectedItemFrame) + NSWidth(self.selectedItemFrame)/2, NSMinY(self.selectedItemFrame) + NSHeight(self.selectedItemFrame)/2);

    // The view is shorter than the arrow for the first and last frames of the animation, and a
    // negative height would leave the path inside out.
    let backgroundHeight = MAX(0.0, NSHeight(self.bounds) - self.arrowSize.height);
    let backgroundRect   = NSMakeRect(NSMinX(self.bounds), NSMinY(self.bounds), NSWidth(self.bounds)+2, backgroundHeight);
    let arrowLeftPoint  = NSMakePoint(itemCenterPoint.x - self.arrowSize.width/2, NSMaxY(backgroundRect));
    let arrowTopPoint   = NSMakePoint(itemCenterPoint.x, NSMaxY(self.bounds) - 1);
    let arrowRightPoint = NSMakePoint(itemCenterPoint.x + self.arrowSize.width/2, NSMaxY(backgroundRect));

    let backgroundPath = NSBezierPath.bezierPath;
    backgroundPath.lineWidth = 0.5;

    [backgroundPath moveToPoint:NSMakePoint(NSMinX(backgroundRect), NSMaxY(backgroundRect))];
    [backgroundPath lineToPoint:arrowLeftPoint];
    [backgroundPath curveToPoint:arrowTopPoint
                   controlPoint1:NSMakePoint(itemCenterPoint.x - self.arrowSize.width/4, NSMaxY(backgroundRect))
                   controlPoint2:NSMakePoint(itemCenterPoint.x - self.arrowSize.width/7, NSMaxY(backgroundRect) + self.arrowSize.height)];
    [backgroundPath curveToPoint:arrowRightPoint
                   controlPoint1:NSMakePoint(itemCenterPoint.x + self.arrowSize.width/7, NSMaxY(backgroundRect) + self.arrowSize.height)
                   controlPoint2:NSMakePoint(itemCenterPoint.x + self.arrowSize.width/4, NSMaxY(backgroundRect))];
    [backgroundPath lineToPoint:NSMakePoint(NSMaxX(backgroundRect), NSMaxY(backgroundRect))];
    [backgroundPath lineToPoint:NSMakePoint(NSMaxX(backgroundRect), NSMinY(backgroundRect))];
    [backgroundPath lineToPoint:NSMakePoint(NSMinX(backgroundRect), NSMinY(backgroundRect))];
    [backgroundPath closePath];

    [NSColor.gridItemDetailColor setFill];
    [backgroundPath fill];

    [NSColor.gridItemDetailTopLineColor setStroke];
    [backgroundPath stroke];


    let bottomLinePath = NSBezierPath.bezierPath;
    bottomLinePath.lineWidth = 1;
    [bottomLinePath moveToPoint:NSMakePoint(NSMinX(backgroundRect), NSMinY(backgroundRect)+bottomLinePath.lineWidth/2)];
    [bottomLinePath lineToPoint:NSMakePoint(NSMaxX(backgroundRect), NSMinY(backgroundRect)+bottomLinePath.lineWidth/2)];

    [NSColor.gridItemDetailBottomLineColor setStroke];
    [bottomLinePath stroke];
}

@end
