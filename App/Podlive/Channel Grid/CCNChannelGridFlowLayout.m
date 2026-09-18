//
//  Created by Frank Gregor on 06/03/2017.
//  Copyright © 2017 cocoa:naut. All rights reserved.
//

#import <QuartzCore/QuartzCore.h>
#import "CCNChannelGridFlowLayout.h"
#import "CCNChannelGridItem.h"
#import "CCNChannelGridItemDetailView.h"

const CGFloat kGridItemWidth = 156.0;
const CGFloat kGridItemHeight = 224.0;
const CGFloat kGridItemPadding = 16.0;

// How close to the bottom edge of the opened podcast something may start and still count as being below
// it. Half a point, which is less than anything a layout places on purpose and more than the rounding
// that puts a header on that edge rather than a hair above it.
static const CGFloat kDisplacementTolerance = 0.5;

const CGFloat kLinePadding = 10.0;
const CGFloat kSectionHeaderHeight = 40.0;

// How much of the way out a cover in the live section has faded away by. Short of the whole journey,
// so it has gone before the section has, rather than still being there as it slips under the title bar.
static const CGFloat kLiveSectionFadeShare = 0.6;

const CGFloat kCollapsedHeight = 0;
const CGFloat kDetailViewExpandedHeight = 280.0;
const CGFloat kDetailViewTopMargin = 5.0;


NSCollectionViewSupplementaryElementKind const CCNCollectionElementKindItemDetail     = @"CCNCollectionElementKindItemDetail";
NSCollectionViewSupplementaryElementKind const CCNSelectedItemFrameKeyPath            = @"selectedItemFrame";


@interface CCNChannelGridFlowLayout () {
    CADisplayLink *_displayLink;
    CADisplayLink *_sectionDisplayLink;
}
@property (nonatomic, strong) NSIndexPath *selectedIndexPath;
@property (nonatomic, assign) NSRect selectedItemFrame;
@property (nonatomic, assign, getter=isAnimating) BOOL animating;
@property (nonatomic, assign, getter=isPushAnimation) BOOL pushAnimation;

/** How tall the panel stands at this moment, which is what every frame below is laid out around. */
@property (nonatomic, assign) CGFloat detailViewHeight;
@property (nonatomic, assign) CFTimeInterval animationBegan;
@property (nullable, copy) CCNChannelGridFlowLayoutAnimationCompletion animationCompletion;

// The live section travels on its own link rather than sharing the panel's, because the last live
// stream can end whilst a panel is open and the two movements are unrelated.
//
// How far the whole grid is lifted at this moment. At nought the live section stands where the flow
// layout put it; at its full extent the section sits entirely above the window and the grid below has
// closed over it.
@property (nonatomic, assign) CGFloat liveSectionOffset;
@property (nonatomic, assign) CGFloat liveSectionExtent;
@property (nonatomic, assign) BOOL liveSectionVisible;
@property (nonatomic, assign) CFTimeInterval sectionAnimationBegan;
@property (nonatomic, assign) CGFloat sectionAnimationFromOffset;
@property (nullable, copy) CCNChannelGridFlowLayoutAnimationCompletion sectionAnimationCompletion;
@end

CGFloat CCNGridWindowWidthForColumns(NSUInteger columns) {
    if (columns == 0) {
        return 0.0;
    }

    return (columns * kGridItemWidth) + ((columns - 1) * kGridItemPadding) + (2 * kCCNGridEdgePadding);
}

@implementation CCNChannelGridFlowLayout

- (instancetype)init {
    self = [super init];
    if (!self) return nil;

    // The gap under the title bar at the top, and at the sides the part of the window's padding the
    // clip does not keep. Those two add up to kCCNGridEdgePadding, so the covers stand where they
    // always did whilst the clip sits far enough out for the badge on the last column to keep its
    // circle. Nothing at the bottom, where the clip alone holds the full padding: a row scrolling past
    // is cut at the clip's edge, so that edge is the gap the eye sees and no inset can stand in for it.
    self.sectionInset            = NSEdgeInsetsMake(kCCNGridEdgePadding,
                                                    kCCNSubscribeBadgeOverhang,
                                                    0.0,
                                                    kCCNSubscribeBadgeOverhang);
    self.minimumInteritemSpacing = kGridItemPadding;
    self.minimumLineSpacing      = kLinePadding;
    self.itemSize                = NSMakeSize(kGridItemWidth, kGridItemHeight);
    self.estimatedItemSize       = NSZeroSize;

    self.selectedItemFrame = NSZeroRect;
    self.animating = NO;

    // Nothing is live until the first update says otherwise, and the section is not brought in on the
    // way in the first time, which would be an animation before anybody has looked.
    _liveSectionVisible = NO;
    _liveSectionOffset = 0.0;

    return self;
}

// MARK: - API

- (void)expandDetailViewAtIndexPath:(NSIndexPath *)indexPath completion:(CCNChannelGridFlowLayoutAnimationCompletion)completion {
    self.selectedIndexPath = indexPath;
    [self expandWithCompletion:completion];
}

- (void)collapseDetailViewWithCompletion:(CCNChannelGridFlowLayoutAnimationCompletion)completion {
    [self collapseWithCompletion:completion];
}

// MARK: - The live section

- (void)collapseLiveSectionWithCompletion:(CCNChannelGridFlowLayoutAnimationCompletion)completion {
    self.liveSectionVisible = NO;
    self.liveSectionExtent = [self measuredLiveSectionExtent];
    [self startSectionAnimationWithCompletion:completion];
}

- (void)revealLiveSectionWithChange:(CCNChannelGridFlowLayoutAnimationCompletion)change
                         completion:(CCNChannelGridFlowLayoutAnimationCompletion)completion {
    // How much taller the grid becomes is the distance the section has to come down, and it is read
    // from either side of the change rather than added up from header and cover heights. Measured, the
    // two differ: the grid grows by 264 points where the parts come to 314, because the gap and the
    // header of the section below belong to that section and do not move.
    let before = [super collectionViewContentSize].height;
    if (change) {
        change();
    }
    let after = [super collectionViewContentSize].height;

    self.liveSectionVisible = YES;
    self.liveSectionExtent = MAX(after - before, 0.0);

    // Lifted in the same breath as the change, so the grid is never drawn with the section in place.
    self.liveSectionOffset = self.liveSectionExtent;
    [self startSectionAnimationWithCompletion:completion];
}

- (void)resetLiveSection {
    [_sectionDisplayLink invalidate];
    _sectionDisplayLink = nil;
    self.sectionAnimationCompletion = nil;
    self.liveSectionOffset = 0.0;
    [self invalidateLayout];
}

- (void)startSectionAnimationWithCompletion:(CCNChannelGridFlowLayoutAnimationCompletion)completion {
    self.sectionAnimationBegan = 0.0;
    self.sectionAnimationFromOffset = self.liveSectionOffset;
    self.sectionAnimationCompletion = completion;

    if (_sectionDisplayLink) {
        return;
    }

    _sectionDisplayLink = [self.collectionView displayLinkWithTarget:self selector:@selector(_handleSectionDisplayLink:)];
    [_sectionDisplayLink addToRunLoop:NSRunLoop.mainRunLoop forMode:NSRunLoopCommonModes];
}

// How much room the live section itself takes, from the top of its header to the bottom of its lowest
// cover. What lies between it and the section below belongs to that section and stays where it is, so
// counting to the next cover would send the grid 50 points too far.
- (CGFloat)measuredLiveSectionExtent {
    let liveIndexPath = [NSIndexPath indexPathForItem:0 inSection:CCNChannelSectionLive];
    let header = [super layoutAttributesForSupplementaryViewOfKind:NSCollectionElementKindSectionHeader atIndexPath:liveIndexPath];
    if (!header) {
        return self.liveSectionExtent;
    }

    var bottom = NSMaxY(header.frame);
    for (NSInteger index = 0; index < [self.collectionView numberOfItemsInSection:CCNChannelSectionLive]; index++) {
        let item = [super layoutAttributesForItemAtIndexPath:[NSIndexPath indexPathForItem:index inSection:CCNChannelSectionLive]];
        bottom = MAX(bottom, NSMaxY(item.frame));
    }

    return MAX(bottom - NSMinY(header.frame), 0.0);
}

// It settles rather than falls. What the eye follows here is the grid closing over the section that
// has left, and a grid arriving somewhere slows into it; the fall curve everything else leaves on
// would have it accelerating away at the moment it comes to rest.
- (void)_handleSectionDisplayLink:(CADisplayLink *)displayLink {
    if (self.sectionAnimationBegan == 0.0) {
        self.sectionAnimationBegan = displayLink.timestamp;
    }

    let elapsed = displayLink.timestamp - self.sectionAnimationBegan;
    let finished = (elapsed >= kCCNDepartureDuration);
    let target = (self.liveSectionVisible ? 0.0 : self.liveSectionExtent);

    self.liveSectionOffset = (finished
                              ? target
                              : self.sectionAnimationFromOffset + ((target - self.sectionAnimationFromOffset) * CCNSettlingProgress(elapsed, kCCNDepartureDuration)));
    [self invalidateLayout];

    if (!finished) {
        return;
    }

    [_sectionDisplayLink invalidate];
    _sectionDisplayLink = nil;

    let completion = self.sectionAnimationCompletion;
    self.sectionAnimationCompletion = nil;
    if (completion) {
        completion();
    }
}

- (NSSize)collectionViewContentSize {
    var contentSize = [super collectionViewContentSize];

    if (self.selectedIndexPath) {
        contentSize.height += self.detailViewHeight;
    }

    // What the grid has been lifted by is no longer in the window, so the content is that much shorter
    // and the last row still reaches the bottom edge.
    contentSize.height -= self.liveSectionOffset;

    return contentSize;
}

- (NSArray *)layoutAttributesForElementsInRect:(NSRect)rect {
    // Grab computed attributes from parent
    NSMutableArray<__kindof NSCollectionViewLayoutAttributes *> *attributes = [[super layoutAttributesForElementsInRect:rect] mutableCopy];

    if (self.selectedIndexPath) {
        // and find the selected item
        for (NSCollectionViewLayoutAttributes *layoutAttributes in attributes) {
            if ([layoutAttributes.indexPath isEqual:self.selectedIndexPath]) {
                if (layoutAttributes.representedElementCategory == NSCollectionElementCategoryItem) {
                    self.selectedItemFrame = layoutAttributes.frame;
                }
            }
        }

        // The frame of all items after the selected item whose are placed in the next+ rows
        // must be adjusted according to the height of detailed supplementary view.
        for (NSCollectionViewLayoutAttributes *layoutAttributes in attributes) {
            layoutAttributes.frame = [self frameForDisplacedAttributes:layoutAttributes];
        }

        // calculate layout attributes for detail view and add it to the attributes set
        // -> deail view will be displayed
        [attributes addObject:[self layoutAttributesForSupplementaryViewOfKind:CCNCollectionElementKindItemDetail atIndexPath:self.selectedIndexPath]];
    }

    for (NSCollectionViewLayoutAttributes *layoutAttributes in attributes) {
        [self liftBySectionOffset:layoutAttributes];
        [self holdBackIfArrivingOutOfSight:layoutAttributes];
    }

    return attributes;
}

// Nothing at all of an item whose arrival is still to come. Set on the attributes rather than on the
// view, because a collection view puts hidden and the layer's transform back whenever it lays out, and
// these are what it reads instead.
- (void)holdBackIfArrivingOutOfSight:(NSCollectionViewLayoutAttributes *)layoutAttributes {
    if (!self.itemArrivingOutOfSight) {
        return;
    }

    if (layoutAttributes.representedElementCategory != NSCollectionElementCategoryItem) {
        return;
    }

    if ([layoutAttributes.indexPath isEqual:self.itemArrivingOutOfSight]) {
        layoutAttributes.alpha = 0.0;
    }
}

- (void)setItemArrivingOutOfSight:(NSIndexPath *)itemArrivingOutOfSight {
    _itemArrivingOutOfSight = itemArrivingOutOfSight;

    [self invalidateLayout];
}

// Everything in the grid is lifted by the same amount, which is what makes the live section leave
// through the top of the window whilst the rows below follow it up and close over it. Nothing is
// resized: the section that is leaving stays whole until it is out of sight.
//
// The covers in that section fade as they go, and are gone before the movement is, so what the eye
// follows at the end is the grid closing rather than a picture sliding in under the title bar.
- (void)liftBySectionOffset:(NSCollectionViewLayoutAttributes *)layoutAttributes {
    if (self.liveSectionOffset <= 0.0) {
        return;
    }

    var frame = layoutAttributes.frame;
    frame.origin.y -= self.liveSectionOffset;
    layoutAttributes.frame = frame;

    if (layoutAttributes.representedElementCategory != NSCollectionElementCategoryItem
        || layoutAttributes.indexPath.section != CCNChannelSectionLive
        || self.liveSectionExtent <= 0.0) {
        return;
    }

    let travelled = self.liveSectionOffset / self.liveSectionExtent;
    layoutAttributes.alpha = 1.0 - MIN(travelled / kLiveSectionFadeShare, 1.0);
}

- (NSCollectionViewLayoutAttributes *)layoutAttributesForItemAtIndexPath:(NSIndexPath *)indexPath {
    let layoutAttributes = [super layoutAttributesForItemAtIndexPath:indexPath];
    layoutAttributes.frame = [self frameForDisplacedAttributes:layoutAttributes];
    [self liftBySectionOffset:layoutAttributes];
    [self holdBackIfArrivingOutOfSight:layoutAttributes];

    return layoutAttributes;
}

- (NSCollectionViewLayoutAttributes *)layoutAttributesForSupplementaryViewOfKind:(NSString *)elementKind atIndexPath:(NSIndexPath *)indexPath {
    if ([elementKind isEqualToString:CCNCollectionElementKindItemDetail]) {
        let layoutAttributes = [NSCollectionViewLayoutAttributes layoutAttributesForSupplementaryViewOfKind:elementKind withIndexPath:indexPath];
        let detailedViewRect = NSMakeRect(NSMinX(self.collectionView.frame),
                                          NSMaxY(self.selectedItemFrame) + kDetailViewTopMargin,
                                          self.collectionViewContentSize.width,
                                          self.detailViewHeight);

        layoutAttributes.frame = detailedViewRect;

        return layoutAttributes;
    }

    let superAttributes = [super layoutAttributesForSupplementaryViewOfKind:elementKind atIndexPath:indexPath];
    superAttributes.frame = [self frameForDisplacedAttributes:superAttributes];
    [self liftBySectionOffset:superAttributes];

    return superAttributes;
}

- (NSSet<NSIndexPath *> *)indexPathsToDeleteForSupplementaryViewOfKind:(NSString *)elementKind {
    if ([elementKind isEqualToString:CCNCollectionElementKindItemDetail]) {
        return [self.collectionView indexPathsForVisibleSupplementaryElementsOfKind:elementKind];
    }
    return [NSSet setWithArray:@[]];
}

- (NSSize)collectionView:(NSCollectionView *)collectionView layout:(NSCollectionViewLayout*)collectionViewLayout sizeForItemAtIndexPath:(NSIndexPath *)indexPath {
    return NSMakeSize(kGridItemWidth, kGridItemHeight);
}

// MARK: - Frame Calculation

// Everything that lies below the opened podcast moves down by the height of what opened.
//
// Below is decided against the bottom edge of that podcast, and the comparison allows for landing on
// it exactly. The heading of the section underneath does land on it exactly, because a flow layout puts
// a section's header straight after the row above with nothing in between, and a strict comparison left
// that one heading standing where it was whilst everything under it moved. It then sat in the middle of
// the opened podcast.
- (NSRect)frameForDisplacedAttributes:(NSCollectionViewLayoutAttributes *)inAttributes {
    var attributesFrame = inAttributes.frame;
    if (!self.selectedIndexPath) {
        return attributesFrame;
    }

    if (NSMinY(attributesFrame) >= NSMaxY(self.selectedItemFrame) - kDisplacementTolerance) {
        attributesFrame.origin.y += self.detailViewHeight + kDetailViewTopMargin;
    }

    return attributesFrame;
}

// MARK: - Animation Handling

- (void)expandWithCompletion:(CCNChannelGridFlowLayoutAnimationCompletion)completion {
    self.animationCompletion = completion;
    [self _performAnimationForPush:YES];
}

- (void)collapseWithCompletion:(CCNChannelGridFlowLayoutAnimationCompletion)completion {
    self.animationCompletion = completion;
    [self _performAnimationForPush:NO];
}

// The panel opens on the spring everything arriving in this window rides, so it carries a little past
// its height and settles back, and it shuts on the curve everything leaving falls on. Its height is
// stepped here rather than animated, because what moves with it is the layout of every row below.
- (void)_performAnimationForPush:(BOOL)push {
    self.pushAnimation = push;
    self.animationBegan = 0.0;

    if (!self.animating)
        [self _createDisplayLink];

    self.animating = YES;
}

- (void)_createDisplayLink {
    // NSView.displayLink replaces CVDisplayLink on macOS 15+. It is bound to the collection view's
    // current display and fires its callback on the main thread, so the per-frame UI updates below
    // need no further hop onto the main queue.
    _displayLink = [self.collectionView displayLinkWithTarget:self selector:@selector(_handleDisplayLink:)];
    [_displayLink addToRunLoop:NSRunLoop.mainRunLoop forMode:NSRunLoopCommonModes];
}

- (void)_releaseDisplayLink {
    if (_displayLink) {
        [_displayLink invalidate];
        _displayLink = nil;
    }
}

// MARK: - Display Link Render Callback

- (void)_handleDisplayLink:(CADisplayLink *)displayLink {
    if (self.animationBegan == 0.0) {
        self.animationBegan = displayLink.timestamp;
    }

    let elapsed = displayLink.timestamp - self.animationBegan;
    var finished = NO;

    if (self.isPushAnimation) {
        finished = (elapsed >= kCCNArrivalDuration);
        self.detailViewHeight = (finished ? kDetailViewExpandedHeight
                                          : kDetailViewExpandedHeight * (1.0 - CCNArrivalRemainder(elapsed)));
    }
    else {
        finished = (elapsed >= kCCNDepartureDuration);
        self.detailViewHeight = (finished ? kCollapsedHeight
                                          : kDetailViewExpandedHeight * (1.0 - CCNDepartureProgress(elapsed)));
    }

    // The whole layout has to be recomputed on every frame, so an invalidation context naming only the
    // detail element does not work here: -layoutAttributesForElementsInRect: is the one place that
    // reads selectedItemFrame off the selected item and pushes every item below it down. Skip that pass
    // and the detail view lands at the top of the collection view and the row never splits open.
    //
    // A new height is all the detail view needs. It keeps its contents at full opacity and slides them
    // behind its own top edge, which CCNChannelGridItemDetailView handles on its own.
    [self invalidateLayout];

    if (!finished) {
        return;
    }

    [self _releaseDisplayLink];

    // Forgotten before whoever was waiting is told, because that is where the list gets replaced. Told
    // first, the layout would still be holding the row that was open, and on its next pass it would ask
    // the grid for that row's detail after the podcast had left the list altogether.
    if (!self.isPushAnimation) {
        self.selectedIndexPath = nil;
    }

    if (self.animationCompletion) {
        self.animationCompletion();
    }

    self.animating = NO;
}

@end
