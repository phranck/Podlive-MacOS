//
//  Created by Frank Gregor on 21.09.26.
//  Copyright © 2026 cocoa:naut. All rights reserved.
//

#import "LWPlayerAirPlayPopoverController.h"
#import "LWAirPlayBrowser.h"
#import "LWAirPlayReceiver.h"
#import "LWReceiverPicture.h"

#import "NSFont+Podlive.h"
#import "NSImage+Podlive.h"

static const CGFloat kContentPadding = 6.0;
static const CGFloat kContentWidth = 340.0;

// Taller than the device picture it holds, so a row has room above and below the largest thing in
// it. Below about 46 the picture meets the row's edge and the list reads as one block rather than as
// a set of rows.
static const CGFloat kRowHeight = 48.0;
static const CGFloat kRowInset = 8.0;
static const CGFloat kRowSpacing = 12.0;

// How much room the device gets. A photograph of a speaker is a picture of a thing rather than a
// glyph, so it needs to be read as one.
static const CGFloat kRowSymbolWidth = 44.0;

// What a drawn symbol is set at, to stand as tall in the row as a photograph beside it does.
static const CGFloat kRowSymbolPointSize = 34.0;

/// The name of the destination, large enough to read across a room from the player bar.
static const CGFloat kRowFontSize = 17.0;

/// The switch on the right of every row, sized to be hit rather than aimed at.
static const CGFloat kRowToggleSize = 24.0;

/// How far the hover mark is inset from the row, and how round it is.
static const CGFloat kHoverInset = 3.0;
static const CGFloat kHoverCornerRadius = 9.0;

// The rule between this Mac and the speakers, and the room around it.
static const CGFloat kSeparatorRowHeight = 13.0;

// Enough for the Mac plus a handful of speakers. Beyond that the list scrolls rather than growing
// past the window.
static const CGFloat kMaximumListHeight = 520.0;

/// Where the fixed rows sit. Everything from kFirstReceiverRow down is a speaker on the network.
typedef NS_ENUM(NSInteger, LWAirPlayRow) {
    /// Always first, and always there, because the audio has to be somewhere.
    LWAirPlayRowThisMac = 0,

    /// A rule rather than a destination, so it takes no click and carries no name.
    LWAirPlayRowSeparator = 1,
};

static const NSInteger kFirstReceiverRow = 2;

/**
 A row that draws a mark behind itself whilst the pointer is over it.

 A list of destinations is a list of things to click, and without this nothing says so, because the
 rows do not highlight on selection either: which one is in force is said by the switch on the right.

 Whether it is the row under the pointer is decided by the table rather than here. A tracking area
 per row goes wrong in exactly the ways this list makes easy, because every row is rebuilt each time
 a speaker appears or goes away, and a row rebuilt under a still pointer never hears that the pointer
 is on it.
 */
@interface LWAirPlayRowView : NSTableRowView
@property (nonatomic, assign) BOOL hovered;
@property (nonatomic, assign) BOOL marksHover;
@end

@implementation LWAirPlayRowView

- (void)setHovered:(BOOL)hovered {
    if (_hovered == hovered) return;

    _hovered = hovered;
    self.needsDisplay = YES;
}

- (void)drawBackgroundInRect:(NSRect)dirtyRect {
    [super drawBackgroundInRect:dirtyRect];

    if (!self.hovered || !self.marksHover) {
        return;
    }

    let mark = [NSBezierPath bezierPathWithRoundedRect:NSInsetRect(self.bounds, kHoverInset, kHoverInset)
                                               xRadius:kHoverCornerRadius
                                               yRadius:kHoverCornerRadius];
    [NSColor.quaternaryLabelColor setFill];
    [mark fill];
}

@end


/**
 The list, which is what knows where the pointer is.

 One tracking area over the whole visible list, and the row under the pointer worked out from its
 position. That survives the list being rebuilt and it survives scrolling, neither of which a
 tracking area on a row does.
 */
@interface LWAirPlayTableView : NSTableView

/// The row the pointer is over, or -1 for none.
@property (nonatomic, readonly) NSInteger hoveredRow;

@end

@implementation LWAirPlayTableView {
    NSTrackingArea *_tracking;
}

- (instancetype)init {
    self = [super initWithFrame:NSZeroRect];
    if (!self) return nil;

    _hoveredRow = -1;

    return self;
}

- (void)updateTrackingAreas {
    [super updateTrackingAreas];

    if (_tracking) {
        [self removeTrackingArea:_tracking];
    }

    // In the visible rect, so AppKit keeps it in step with scrolling by itself, and reporting
    // movement as well as entry, because the pointer crosses between rows without ever leaving.
    _tracking = [[NSTrackingArea alloc] initWithRect:NSZeroRect
                                             options:(NSTrackingMouseMoved |
                                                      NSTrackingMouseEnteredAndExited |
                                                      NSTrackingActiveInActiveApp |
                                                      NSTrackingInVisibleRect)
                                               owner:self
                                            userInfo:nil];
    [self addTrackingArea:_tracking];
}

- (void)mouseEntered:(NSEvent *)event {
    [self markRowUnderPointerOf:event];
}

- (void)mouseMoved:(NSEvent *)event {
    [self markRowUnderPointerOf:event];
}

- (void)mouseExited:(NSEvent *)event {
    [self markRow:-1];
}

- (void)markRowUnderPointerOf:(NSEvent *)event {
    [self markRow:[self rowAtPoint:[self convertPoint:event.locationInWindow fromView:nil]]];
}

- (void)markRow:(NSInteger)row {
    if (row == _hoveredRow) return;

    let previous = _hoveredRow;
    _hoveredRow = row;

    // Asked for without making them, because a row that is not on screen has nothing to redraw.
    ((LWAirPlayRowView *)[self rowViewAtRow:previous makeIfNecessary:NO]).hovered = NO;
    ((LWAirPlayRowView *)[self rowViewAtRow:row makeIfNecessary:NO]).hovered = YES;
}

@end


@interface LWPlayerAirPlayPopoverController () <NSTableViewDataSource, NSTableViewDelegate>
@property (nonatomic, strong) LWAirPlayBrowser *browser;
@property (nonatomic, strong) NSScrollView *scrollView;
@property (nonatomic, strong) LWAirPlayTableView *tableView;
@property (nonatomic, strong) NSLayoutConstraint *listHeight;

/// What the browser has found, sorted by name. The Mac is not in here; it is row zero.
@property (nonatomic, strong) NSArray<LWAirPlayReceiver *> *receivers;
@end

@implementation LWPlayerAirPlayPopoverController

- (instancetype)init {
    self = [super initWithNibName:nil bundle:nil];
    if (!self) return nil;

    _receivers = @[];

    return self;
}

- (void)loadView {
    self.view = NSView.new;
    self.view.translatesAutoresizingMaskIntoConstraints = NO;

    [self setupList];
    [self setupConstraints];
}

- (void)viewWillAppear {
    [super viewWillAppear];

    // A browse costs a socket and a thread, so it runs whilst somebody is looking and not otherwise.
    if (!self.browser) {
        _browser = LWAirPlayBrowser.new;

        @weakify(self);
        _browser.receiversChangedHandler = ^(NSArray<LWAirPlayReceiver *> *receivers) {
            @strongify(self);
            [self adoptReceivers:receivers];
        };
    }

    [self.browser start];
    [self.tableView reloadData];
    [self updateListHeight];
}

- (void)viewDidDisappear {
    [super viewDidDisappear];

    [self.browser stop];
}

// MARK: - Custom Accessors

- (void)setChosenReceiver:(LWAirPlayReceiver *)chosenReceiver {
    _chosenReceiver = chosenReceiver;

    if (self.isViewLoaded) {
        [self.tableView reloadData];
    }
}

// MARK: - Setup

- (void)setupList {
    _tableView = LWAirPlayTableView.new;
    _tableView.headerView = nil;
    _tableView.rowHeight = kRowHeight;
    _tableView.backgroundColor = NSColor.clearColor;
    _tableView.style = NSTableViewStyleInset;
    _tableView.selectionHighlightStyle = NSTableViewSelectionHighlightStyleNone;
    _tableView.dataSource = self;
    _tableView.delegate = self;
    _tableView.target = self;
    _tableView.action = @selector(rowClicked:);

    let column = [[NSTableColumn alloc] initWithIdentifier:@"destination"];
    column.resizingMask = NSTableColumnAutoresizingMask;
    [_tableView addTableColumn:column];

    _scrollView = NSScrollView.new;
    _scrollView.translatesAutoresizingMaskIntoConstraints = NO;
    _scrollView.drawsBackground = NO;
    _scrollView.hasVerticalScroller = YES;
    _scrollView.autohidesScrollers = YES;
    _scrollView.documentView = _tableView;

    [self.view addSubview:_scrollView];
}

// MARK: - Auto Layout

- (void)setupConstraints {
    _listHeight = [self.scrollView.heightAnchor constraintEqualToConstant:kRowHeight];

    [NSLayoutConstraint activateConstraints:@[
        [self.scrollView.topAnchor constraintEqualToAnchor:self.view.topAnchor constant:kContentPadding],
        [self.scrollView.leftAnchor constraintEqualToAnchor:self.view.leftAnchor constant:kContentPadding],
        [self.scrollView.rightAnchor constraintEqualToAnchor:self.view.rightAnchor constant:-kContentPadding],
        [self.scrollView.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor constant:-kContentPadding],
        [self.scrollView.widthAnchor constraintEqualToConstant:kContentWidth],
        _listHeight,
    ]];
}

// The popover grows with the list as speakers are found, up to the point where it would be taller
// than it is useful, and scrolls from there.
- (void)updateListHeight {
    let rows = (CGFloat)(self.receivers.count + 1);
    let wanted = (rows * kRowHeight) + kSeparatorRowHeight;

    self.listHeight.constant = MIN(wanted, kMaximumListHeight);
}

// MARK: - NSTableViewDataSource

- (NSInteger)numberOfRowsInTableView:(NSTableView *)tableView {
    // This Mac and the rule under it are always there, whether or not anything was found.
    return (NSInteger)self.receivers.count + kFirstReceiverRow;
}

// MARK: - NSTableViewDelegate

- (CGFloat)tableView:(NSTableView *)tableView heightOfRow:(NSInteger)row {
    return (row == LWAirPlayRowSeparator ? kSeparatorRowHeight : kRowHeight);
}

- (NSTableRowView *)tableView:(NSTableView *)tableView rowViewForRow:(NSInteger)row {
    let rowView = LWAirPlayRowView.new;

    // The rule is not something to click, so it does not light up when the pointer crosses it.
    rowView.marksHover = (row != LWAirPlayRowSeparator);

    // Taken from the list rather than waited for, so a row built under a still pointer, which is
    // every row each time a speaker appears, comes out marked straight away.
    rowView.hovered = (row == self.tableView.hoveredRow);

    return rowView;
}

- (NSView *)tableView:(NSTableView *)tableView viewForTableColumn:(NSTableColumn *)column row:(NSInteger)row {
    if (row == LWAirPlayRowSeparator) {
        return [self separatorView];
    }

    let receiver = [self receiverForRow:row];
    let chosen = [self isChosenRow:row];

    let cell = NSTableCellView.new;

    let symbol = [NSImageView imageViewWithImage:[self symbolForRow:row]];
    symbol.translatesAutoresizingMaskIntoConstraints = NO;
    symbol.imageScaling = NSImageScaleProportionallyUpOrDown;

    // A drawn symbol takes the row's colour, which is how it says whether this is where the audio is
    // going. A photograph carries its own and is left alone.
    if (![self isPictureForRow:row]) {
        symbol.contentTintColor = chosen ? NSColor.controlAccentColor : NSColor.secondaryLabelColor;
    }

    // A speaker may have a picture of itself, and asking it takes a moment. The symbol stands until
    // then, and a speaker that has none keeps it.
    if (receiver) {
        [LWReceiverPicture pictureForReceiver:receiver completionHandler:^(NSImage *picture) {
            if (!picture) return;

            symbol.image = picture;
            symbol.contentTintColor = nil;
        }];
    }

    [cell addSubview:symbol];

    let name = receiver ? receiver.name : NSLocalizedString(@"This Mac", @"AirPlay destination");
    let label = [NSTextField labelWithString:name];
    label.translatesAutoresizingMaskIntoConstraints = NO;
    label.lineBreakMode = NSLineBreakByTruncatingTail;
    label.font = [NSFont fontWithName:NSFont.podliveRegularFontName size:kRowFontSize] ?: [NSFont systemFontOfSize:kRowFontSize];
    label.textColor = chosen ? NSColor.labelColor : NSColor.secondaryLabelColor;
    [cell addSubview:label];

    // A circle rather than a square box, because this switches a destination on rather than filling
    // in a form. Filled and ticked whilst the audio goes there, an empty outline whilst it does not,
    // so every row says what it would do rather than only the one in force saying what it is.
    let on = chosen;
    let toggleName = (on ? @"checkmark.circle.fill" : @"circle");
    let toggleDescription = (on ? NSLocalizedString(@"Playing here", @"AirPlay destination")
                                : NSLocalizedString(@"Play here", @"AirPlay destination"));
    let toggleSize = [NSImageSymbolConfiguration configurationWithPointSize:kRowToggleSize
                                                                    weight:NSFontWeightRegular];
    let toggleSymbol = [NSImage imageWithSystemSymbolName:toggleName accessibilityDescription:toggleDescription];
    let toggle = [NSImageView imageViewWithImage:[toggleSymbol imageWithSymbolConfiguration:toggleSize]];
    toggle.translatesAutoresizingMaskIntoConstraints = NO;
    toggle.contentTintColor = (on ? NSColor.controlAccentColor : NSColor.tertiaryLabelColor);
    [cell addSubview:toggle];

    cell.textField = label;
    cell.imageView = symbol;

    [NSLayoutConstraint activateConstraints:@[
        [symbol.leftAnchor constraintEqualToAnchor:cell.leftAnchor constant:kRowInset],
        [symbol.centerYAnchor constraintEqualToAnchor:cell.centerYAnchor],
        [symbol.widthAnchor constraintEqualToConstant:kRowSymbolWidth],
        // Held to a square as well, because a photograph of a machine arrives at whatever size the
        // system keeps it at and would otherwise decide how tall the row is.
        [symbol.heightAnchor constraintEqualToConstant:kRowSymbolWidth],

        [label.leftAnchor constraintEqualToAnchor:symbol.rightAnchor constant:kRowSpacing],
        [label.centerYAnchor constraintEqualToAnchor:cell.centerYAnchor],

        [toggle.leftAnchor constraintGreaterThanOrEqualToAnchor:label.rightAnchor constant:kRowSpacing],
        [toggle.rightAnchor constraintEqualToAnchor:cell.rightAnchor constant:-kRowInset],
        [toggle.centerYAnchor constraintEqualToAnchor:cell.centerYAnchor],
        [toggle.widthAnchor constraintEqualToConstant:kRowToggleSize],
        [toggle.heightAnchor constraintEqualToConstant:kRowToggleSize],
    ]];

    return cell;
}

// MARK: - Actions

- (void)rowClicked:(NSTableView *)sender {
    let row = sender.clickedRow;
    if (row < 0 || row == LWAirPlayRowSeparator) return;
    if ([self isChosenRow:row]) return;

    let receiver = [self receiverForRow:row];
    self.chosenReceiver = receiver;

    if (self.receiverChangeHandler) {
        self.receiverChangeHandler(receiver);
    }
}

// MARK: - Private

- (void)adoptReceivers:(NSArray<LWAirPlayReceiver *> *)receivers {
    self.receivers = receivers;

    [self.tableView reloadData];
    [self updateListHeight];
}

/// The first two rows are this Mac and the rule under it, so neither carries a receiver.
- (nullable LWAirPlayReceiver *)receiverForRow:(NSInteger)row {
    if (row < kFirstReceiverRow) return nil;

    let index = (NSUInteger)(row - kFirstReceiverRow);

    return index < self.receivers.count ? self.receivers[index] : nil;
}

- (BOOL)isChosenRow:(NSInteger)row {
    if (row == LWAirPlayRowSeparator) return NO;
    if (row == LWAirPlayRowThisMac) return self.chosenReceiver == nil;

    return [[self receiverForRow:row] isEqual:self.chosenReceiver];
}

/// Whether the row starts out showing a photograph rather than a drawn symbol.
- (BOOL)isPictureForRow:(NSInteger)row {
    return (row == LWAirPlayRowThisMac && NSImage.currentDeviceImage != nil);
}

- (NSImage *)symbolForRow:(NSInteger)row {
    if (row == LWAirPlayRowThisMac) {
        let picture = NSImage.currentDeviceImage;
        if (picture) return picture;
    }

    let name = (row == LWAirPlayRowThisMac ? @"desktopcomputer" : @"hifispeaker");
    let symbol = [NSImage imageWithSystemSymbolName:name accessibilityDescription:nil];
    let size = [NSImageSymbolConfiguration configurationWithPointSize:kRowSymbolPointSize
                                                              weight:NSFontWeightRegular];

    return [symbol imageWithSymbolConfiguration:size];
}

// A rule the width of the list, with room either side of it, drawn in the colour AppKit uses for a
// separator so it follows the appearance.
- (NSView *)separatorView {
    let row = NSView.new;

    let rule = NSBox.new;
    rule.boxType = NSBoxSeparator;
    rule.translatesAutoresizingMaskIntoConstraints = NO;
    [row addSubview:rule];

    [NSLayoutConstraint activateConstraints:@[
        [rule.leftAnchor constraintEqualToAnchor:row.leftAnchor constant:kRowInset],
        [rule.rightAnchor constraintEqualToAnchor:row.rightAnchor constant:-kRowInset],
        [rule.centerYAnchor constraintEqualToAnchor:row.centerYAnchor],
    ]];

    return row;
}

@end
