//
//  Created by Frank Gregor on 06/03/2017.
//  Copyright © 2017 cocoa:naut. All rights reserved.
//

#import <QuartzCore/QuartzCore.h>
#import "CCNChannelGridFlowLayout.h"
#import "CCNChannelGridItem.h"
#import "CCNChannelGridItemDetailView.h"
#import "NSBKeyframeAnimation+Animations.h"

const CGFloat kGridItemWidth = 156.0;
const CGFloat kGridItemHeight = 224.0;
const CGFloat kGridItemPadding = 16.0;

const CGFloat kSectionheaderHeight = 40.0;
const CGFloat kSectionInsetYPadding = 8.0;
const CGFloat kSectionInsetXPadding = 10.0;

const CGFloat kLinePadding = 10.0;

const CGFloat kCollapsedHeight = 0;
const CGFloat kDetailViewExpandedHeight = 280.0;
const CGFloat kDetailViewTopMargin = 5.0;

// Opening and closing the detail view share this, so both directions carry the same motion.
static const NSBAnimationType kDetailViewAnimationFunction = AnimationTypeEaseInOutCubic;

NSCollectionViewSupplementaryElementKind const CCNCollectionElementKindItemDetail     = @"CCNCollectionElementKindItemDetail";
NSCollectionViewSupplementaryElementKind const CCNSelectedItemFrameKeyPath            = @"selectedItemFrame";


@interface CCNChannelGridFlowLayout () {
    CADisplayLink *_displayLink;
}
@property (nonatomic, strong) NSIndexPath *selectedIndexPath;
@property (nonatomic, assign) NSRect selectedItemFrame;
@property (nonatomic, assign, getter=isAnimating) BOOL animating;
@property (nonatomic, assign, getter=isPushAnimation) BOOL pushAnimation;
@property (nonatomic, readonly) BOOL isExpanded;
@property (nonatomic, readonly) BOOL canAnimate;
@property (nonatomic, strong) NSArray *animatableHeightValues;
@property (nonatomic, assign) NSUInteger currentStep;
@property (nullable, copy) CCNChannelGridFlowLayoutAnimationCompletion animationCompletion;
@end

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
//    self.headerReferenceSize     = NSMakeSize(CGFLOAT_MAX, kSectionheaderHeight);

    self.selectedItemFrame = NSZeroRect;
    self.animating = NO;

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

- (NSSize)collectionViewContentSize {
    var contentSize = [super collectionViewContentSize];

    if (self.selectedIndexPath) {
        contentSize.height += [self.animatableHeightValues[self.currentStep] doubleValue];
    }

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

    return attributes;
}

- (NSCollectionViewLayoutAttributes *)layoutAttributesForSupplementaryViewOfKind:(NSString *)elementKind atIndexPath:(NSIndexPath *)indexPath {
    if ([elementKind isEqualToString:CCNCollectionElementKindItemDetail]) {
        let layoutAttributes = [NSCollectionViewLayoutAttributes layoutAttributesForSupplementaryViewOfKind:elementKind withIndexPath:indexPath];
        let detailedViewRect = NSMakeRect(NSMinX(self.collectionView.frame),
                                          NSMaxY(self.selectedItemFrame) + kDetailViewTopMargin,
                                          self.collectionViewContentSize.width,
                                          [self.animatableHeightValues[self.currentStep] doubleValue]);

        layoutAttributes.frame = detailedViewRect;

        return layoutAttributes;
    }

    let superAttributes = [super layoutAttributesForSupplementaryViewOfKind:elementKind atIndexPath:indexPath];
    superAttributes.frame = [self frameForDisplacedAttributes:superAttributes];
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

- (NSRect)frameForDisplacedAttributes:(NSCollectionViewLayoutAttributes *)inAttributes {
    var attributesFrame = inAttributes.frame;
    if (self.selectedIndexPath) {
        if (NSMinY(attributesFrame) > (NSMaxY(self.selectedItemFrame))) {
            attributesFrame.origin.y += [self.animatableHeightValues[self.currentStep] doubleValue] + kDetailViewTopMargin;
        }
    }
    return attributesFrame;
}

// MARK: - Custom Accessors

- (BOOL)isExpanded {
    return (self.currentStep == self.animatableHeightValues.count-1);
}

- (BOOL)canAnimate {
    if (self.pushAnimation) {
        return (self.currentStep < self.animatableHeightValues.count-1);
    }
    else {
        return (self.currentStep > 0);
    }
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

- (void)_performAnimationForPush:(BOOL)push {
    self.pushAnimation = push;

    // The values always run from collapsed to expanded, and closing walks the same array backwards, so
    // opening and closing are the one motion played either way round.
    self.animatableHeightValues = [NSBKeyframeAnimation calculatePositionValuesForFunction:kDetailViewAnimationFunction
                                                                                startValue:kCollapsedHeight
                                                                                  endValue:kDetailViewExpandedHeight
                                                                              withDuration:0.45];
    self.currentStep = (push ? 0 : self.animatableHeightValues.count-1);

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
    if (self.canAnimate) {
        if (self.isPushAnimation) {
            self.currentStep++;
        }
        else {
            self.currentStep--;
        }

        // The whole layout has to be recomputed on every frame, so an invalidation context naming
        // only the detail element does not work here: -layoutAttributesForElementsInRect: is the one
        // place that reads selectedItemFrame off the selected item and pushes every item below it
        // down. Skip that pass and the detail view lands at the top of the collection view and the
        // row never splits open.
        //
        // A new height is all the detail view needs. It keeps its contents at full opacity and slides
        // them behind its own top edge, which CCNChannelGridItemDetailView handles on its own.
        [self invalidateLayout];
    }
    else {
        [self _releaseDisplayLink];
        if (self.animationCompletion) {
            self.animationCompletion();
        }

        if (!self.isPushAnimation) {
            self.selectedIndexPath = nil;
        }
        self.animating = NO;
    }
}

@end
