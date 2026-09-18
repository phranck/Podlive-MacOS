//
//  Created by Frank Gregor on 18/09/2026.
//  Copyright © 2026 cocoa:naut. All rights reserved.
//

#import "CCNSegmentedControl.h"
#import "CCNToolbarPillView.h"
#import "CCNToolbarSymbolView.h"

// Every segment is this wide and the control as tall as everything else in the title bar, so the row
// reads as one set of controls rather than as several that happen to stand together.
static const CGFloat kSegmentWidth = 66.0;
static const CGFloat kSegmentSpacing = 6.0;

@interface CCNSegmentedControl ()
@property (nonatomic, strong) CCNToolbarPillView *selectionPill;
@property (nonatomic, strong) CCNToolbarPillView *hoverPill;
@property (nonatomic, copy) NSArray<CCNToolbarSymbolView *> *symbolViews;
@property (nonatomic, assign) NSInteger hoveredIndex;
@property (nonatomic, strong) NSTrackingArea *tracker;
@end

@implementation CCNSegmentedControlSegment

+ (instancetype)segmentWithSymbolName:(NSString *)symbolName label:(NSString *)label {
    let segment = CCNSegmentedControlSegment.new;
    segment->_symbolName = [symbolName copy];
    segment->_label = [label copy];
    segment.enabled = YES;

    return segment;
}

@end


@implementation CCNSegmentedControl

- (instancetype)initWithSegments:(NSArray<CCNSegmentedControlSegment *> *)segments {
    self = [super initWithFrame:NSZeroRect];
    if (!self) return nil;

    _segments = [segments copy];
    _selectedIndex = 0;
    _hoveredIndex = NSNotFound;

    [self buildSubviews];

    return self;
}

// The two surfaces go in first and the marks on top of them, because a view draws its subviews over
// whatever it draws itself and the marks would otherwise be behind the glass.
- (void)buildSubviews {
    _hoverPill = [CCNToolbarPillView pillViewWithStyle:CCNToolbarPillStyleHover];
    _hoverPill.hidden = YES;
    [self addSubview:_hoverPill];

    _selectionPill = [CCNToolbarPillView pillViewWithStyle:CCNToolbarPillStyleSelection];
    [self addSubview:_selectionPill];

    let symbolViews = [NSMutableArray arrayWithCapacity:self.segments.count];
    for (CCNSegmentedControlSegment *segment in self.segments) {
        let symbolView = [CCNToolbarSymbolView symbolViewNamed:segment.symbolName
                                                     inkHeight:kCCNToolbarSymbolInkHeight
                                                         color:NSColor.secondaryLabelColor
                                                   description:segment.label];
        symbolView.toolTip = segment.label;
        [symbolViews addObject:symbolView];
        [self addSubview:symbolView];
    }
    _symbolViews = symbolViews;

    [self updateSymbols];
}

// MARK: - Choosing

- (void)setSelectedIndex:(NSInteger)selectedIndex {
    [self setSelectedIndex:selectedIndex animated:YES];
}

- (void)setSelectedIndex:(NSInteger)selectedIndex animated:(BOOL)animated {
    if (selectedIndex < 0 || selectedIndex >= (NSInteger)self.segments.count || selectedIndex == _selectedIndex) {
        return;
    }

    _selectedIndex = selectedIndex;
    [self updateSymbols];

    let target = [self pillRectAtIndex:selectedIndex];
    if (!animated) {
        self.selectionPill.frame = target;
        return;
    }

    [NSAnimationContext runAnimationGroup:^(NSAnimationContext *context) {
        context.duration = kCCNDepartureDuration;
        context.timingFunction = CCNSettlingCurve();

        self.selectionPill.animator.frame = target;
    } completionHandler:nil];
}

// MARK: - Layout

// Without this the control has no size of its own: a toolbar lays its item out by constraints, and a
// view that states no size collapses to nothing and shows nothing.
- (NSSize)intrinsicContentSize {
    let width = (self.segments.count * kSegmentWidth) + ((self.segments.count - 1) * kSegmentSpacing);

    return NSMakeSize(width, kCCNToolbarItemHeight);
}

- (NSRect)pillRectAtIndex:(NSInteger)index {
    let originX = index * (kSegmentWidth + kSegmentSpacing);

    return NSMakeRect(originX, NSMidY(self.bounds) - kCCNToolbarItemHeight / 2, kSegmentWidth, kCCNToolbarItemHeight);
}

- (void)layout {
    [super layout];

    let radius = kCCNToolbarItemHeight / 2;
    self.selectionPill.cornerRadius = radius;
    self.hoverPill.cornerRadius = radius;
    self.selectionPill.frame = [self pillRectAtIndex:self.selectedIndex];

    if (self.hoveredIndex != NSNotFound) {
        self.hoverPill.frame = [self pillRectAtIndex:self.hoveredIndex];
    }

    for (NSInteger index = 0; index < (NSInteger)self.symbolViews.count; index++) {
        let symbolView = self.symbolViews[index];
        let pillRect = [self pillRectAtIndex:index];
        let size = symbolView.image.size;
        symbolView.frame = NSMakeRect(NSMidX(pillRect) - size.width / 2,
                                      NSMidY(pillRect) - size.height / 2,
                                      size.width,
                                      size.height);
    }
}

- (NSInteger)segmentIndexAtPoint:(NSPoint)point {
    for (NSInteger index = 0; index < (NSInteger)self.segments.count; index++) {
        if (NSPointInRect(point, [self pillRectAtIndex:index])) {
            return index;
        }
    }

    return NSNotFound;
}

- (void)updateTrackingAreas {
    [super updateTrackingAreas];

    if (self.tracker) {
        [self removeTrackingArea:self.tracker];
    }

    self.tracker = [[NSTrackingArea alloc] initWithRect:NSZeroRect
                                                options:(NSTrackingActiveInKeyWindow | NSTrackingMouseEnteredAndExited | NSTrackingMouseMoved | NSTrackingInVisibleRect)
                                                  owner:self
                                               userInfo:nil];
    [self addTrackingArea:self.tracker];
}

// MARK: - Events

- (void)mouseMoved:(NSEvent *)event {
    [self updateHoveredIndexForEvent:event];
}

- (void)mouseEntered:(NSEvent *)event {
    [self updateHoveredIndexForEvent:event];
}

- (void)mouseExited:(NSEvent *)event {
    [self showHoverAtIndex:NSNotFound];
}

- (void)mouseUp:(NSEvent *)event {
    let index = [self segmentIndexAtPoint:[self convertPoint:event.locationInWindow fromView:nil]];
    if (index == NSNotFound || !self.segments[index].isEnabled) {
        return;
    }

    [self setSelectedIndex:index animated:YES];

    if (self.selectionHandler) {
        self.selectionHandler(index);
    }
}

// MARK: - Private

- (void)updateHoveredIndexForEvent:(NSEvent *)event {
    let index = [self segmentIndexAtPoint:[self convertPoint:event.locationInWindow fromView:nil]];

    [self showHoverAtIndex:(index != NSNotFound && self.segments[index].isEnabled ? index : NSNotFound)];
}

// The pointer resting on the chosen segment shows nothing of its own: what is there is the choice.
- (void)showHoverAtIndex:(NSInteger)index {
    let hovered = (index == self.selectedIndex ? NSNotFound : index);
    if (hovered == self.hoveredIndex) {
        return;
    }

    self.hoveredIndex = hovered;

    if (hovered != NSNotFound) {
        self.hoverPill.frame = [self pillRectAtIndex:hovered];
    }

    self.hoverPill.hidden = (hovered == NSNotFound);
}

// The chosen mark stands in full strength and the rest a shade back, so which one is chosen is said
// twice: by the surface under it and by the weight of the mark itself.
- (void)updateSymbols {
    for (NSInteger index = 0; index < (NSInteger)self.segments.count; index++) {
        let segment = self.segments[index];

        self.symbolViews[index].color = (segment.isEnabled
                                         ? (index == self.selectedIndex ? NSColor.labelColor : NSColor.secondaryLabelColor)
                                         : NSColor.tertiaryLabelColor);
    }

    [self setNeedsLayout:YES];
}

@end
