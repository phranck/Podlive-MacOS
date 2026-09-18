//
//  Created by Frank Gregor on 28/02/2017.
//  Copyright © 2017 cocoa:naut. All rights reserved.
//

#import "CCNChannelGridViewController.h"
#import "CCNChannelGridSectionHeaderView.h"
#import "CCNChannelGridItemDetailView.h"
#import "CCNChannelGridItem.h"
#import "CCNChannelGridItemView.h"
#import "CCNChannelGridFlowLayout.h"
#import "CCNChannel.h"

#import "CCNChannel+Convenience.h"
#import "NSDictionary+Podlive.h"
#import "NSImage+Podlive.h"
#import "NSImageView+Podlive.h"
#import "NSView+Podlive.h"
#import "NSWindow+Podlive.h"

#import "PFUser+Podlive.h"

static NSString *const kItemIdentifier               = @"item";
static NSString *const kDetailedItemIdentifier       = @"detailedItem";
static NSString *const kHeaderIdentifier             = @"sectionHeader";
static NSString *const kItemDetailViewIdentifier     = @"itemDetailViewIdentifier";

typedef void(^CCNChannelGridViewDataSourceUpdatedCompletion)(NSSet<NSIndexPath *> *itemsToDelete, NSSet<NSIndexPath *> *itemsToInsert);


@interface CCNChannelGridViewController () <NSCollectionViewDelegate, NSCollectionViewDataSource, CCNChannelGridItemDelegate, CCNChannelGridItemDetailViewDelegate>
@property (nonatomic, strong) NSView *gridClipView;
@property (nonatomic, strong) NSScrollView *scrollView;
@property (nonatomic, strong) NSCollectionView *collectionView;

@property (nonatomic, readonly) NSArray<CCNChannel *> *liveChannels;
@property (nonatomic, readonly) NSArray<CCNChannel *> *offlineChannels;
@property (nonatomic, strong) NSDictionary<NSNumber *, NSArray<CCNChannel *> *> *channels;
@end

@implementation CCNChannelGridViewController

- (void)loadView {
    self.view = NSView.new;
    self.view.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addVibrancyBlendingMode:NSVisualEffectBlendingModeBehindWindow];
}

- (void)viewDidLoad {
    [self setupUI];
    [self setupConstraints];
    [self setupNotifications];

    @weakify(self);

    let channelManager = CCNChannelManager.sharedManager;
    [channelManager updateWithCompletion:^{
        @strongify(self);

        self.channels = channelManager.channelsForCurrentFilterCriteria;

        dispatch_async(dispatch_get_main_queue(), ^{
            @strongify(self);
            self.collectionView.alphaValue = 0;
            [self.collectionView reloadData];
            [self updateHeaderViews];
            [(CCNChannelGridFlowLayout *)self.collectionView.collectionViewLayout resetLiveSection];

            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.25 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                [NSAnimationContext runAnimationGroup:^(NSAnimationContext *context) {
                    context.duration = 0.75;

                    @strongify(self);
                    self.collectionView.animator.alphaValue = 1.0;

                } completionHandler:nil];
            });
        });
    }];

    [super viewDidLoad];
}

// The window's corners are rounded, and the grid stops short of the bottom edge whilst reaching the
// sides, so it is the two bottom corners of the grid that meet a curve. Rounding them by the same
// figure the items take keeps a row being scrolled past from poking into the window's corner.
- (void)viewDidLayout {
    [super viewDidLayout];

    // On a plain view of this controller's own rather than on the scroll view, because a scroll view
    // manages the layers of its clip view for responsive scrolling and does not leave a rounding on
    // them.
    self.gridClipView.layer.cornerRadius = CCNGridClipCornerRadius(self.view.window);
    self.gridClipView.layer.maskedCorners = (kCALayerMinXMinYCorner | kCALayerMaxXMinYCorner);
    self.gridClipView.layer.masksToBounds = YES;

}

// The scroller is inset along with the content, otherwise its knob ends up under the player where
// nobody can reach it.
- (void)setTopInset:(CGFloat)topInset bottomInset:(CGFloat)bottomInset {
    let contentInsets = NSEdgeInsetsMake(topInset, 0, bottomInset, 0);
    if (NSEdgeInsetsEqual(contentInsets, self.scrollView.contentInsets)) {
        return;
    }

    self.scrollView.contentInsets = contentInsets;
    self.scrollView.scrollerInsets = contentInsets;
}

- (void)dealloc {
    [NSNotificationCenter.defaultCenter removeObserver:self];
}

// MARK: - Setup

- (void)setupNotifications {
    let nc = NSNotificationCenter.defaultCenter;
    [nc addObserver:self selector:@selector(handlePushNotificationChannelStateUpdated:)         name:CCNPushNotificationChannelStateUpdated object:nil];
    [nc addObserver:self selector:@selector(handleDidChangeChannelFilterCriteriaNotification:)  name:CCNDidChangeChannelFilterCriteriaNotification object:nil];
    [nc addObserver:self selector:@selector(handleDidChangeChannelSearchTermNotification:)      name:CCNDidChangeChannelSearchTermNotification object:nil];
    [nc addObserver:self selector:@selector(handleUserSessionRecoveredNotification:)           name:CCNUserSessionRecoveredNotification object:nil];
}

- (void)setupUI {
    self.view.wantsLayer = YES;

    NSScrollView *scrollView = NSScrollView.new;
    scrollView.translatesAutoresizingMaskIntoConstraints = NO;
    scrollView.wantsLayer = YES;
    scrollView.borderType = NSNoBorder;
    scrollView.scrollerStyle = NSScrollerStyleOverlay;
    scrollView.hasVerticalScroller = YES;
    scrollView.hasHorizontalScroller = NO;
    scrollView.automaticallyAdjustsContentInsets = NO;

    // The grid pulls away from its ends and springs back, including when there are too few podcasts to
    // fill the window. Left on its own, AppKit only allows that once the content is taller than the
    // view, so a short list would stop dead at both ends whilst a long one gave way.
    scrollView.verticalScrollElasticity = NSScrollElasticityAllowed;
    self.scrollView = scrollView;


    let gridClipView = NSView.new;
    gridClipView.translatesAutoresizingMaskIntoConstraints = NO;
    gridClipView.wantsLayer = YES;

    // The view's own property rather than the layer's masksToBounds. AppKit writes this onto the layer
    // on every display pass, so a layer told to mask directly is told not to again a moment later.
    gridClipView.clipsToBounds = YES;
    self.gridClipView = gridClipView;


    NSCollectionView *collectionView = NSCollectionView.new;
    collectionView.wantsLayer = YES;
    collectionView.collectionViewLayout = CCNChannelGridFlowLayout.new;
    collectionView.selectable = YES;
    collectionView.allowsMultipleSelection = NO;
    collectionView.allowsEmptySelection = YES;
    collectionView.delegate = self;
    collectionView.dataSource = self;
    collectionView.layer.backgroundColor = NSColor.clearColor.CGColor;
    collectionView.backgroundColors = @[ NSColor.clearColor ];

    [collectionView registerClass:CCNChannelGridItem.class              forItemWithIdentifier:kItemIdentifier];
    [collectionView registerClass:CCNChannelGridSectionHeaderView.class forSupplementaryViewOfKind:NSCollectionElementKindSectionHeader withIdentifier:kHeaderIdentifier];
    [collectionView registerClass:CCNChannelGridItemDetailView.class    forSupplementaryViewOfKind:CCNCollectionElementKindItemDetail   withIdentifier:kItemDetailViewIdentifier];

    self.collectionView = collectionView;


    self.scrollView.documentView = self.collectionView;
    [self.view addSubview:self.gridClipView];
    [self.gridClipView addSubview:self.scrollView];
}

// The scroll view fills the window edge to edge and never moves. What the title bar and the player
// need is kept as content insets instead, in -updateContentInsets.
- (void)setupConstraints {
    [NSLayoutConstraint activateConstraints:@[
        [self.gridClipView.topAnchor constraintEqualToAnchor:self.gridClipView.superview.topAnchor],
        // The same distance from the window on three sides, which is what lets the rounding below be
        // concentric with the window's own corner. Only the top is left flush, because the grid passes
        // behind the title bar there on purpose.
        //
        // It sits on the scroll view rather than on this controller's view, because that view carries
        // the vibrant backdrop and shortening it would leave the window's own colour showing as a
        // stripe. A section inset would not do it either: that belongs to the content, so it shows at
        // the end of the list and nowhere else, whilst a row being scrolled past runs into the edge.
        [self.gridClipView.bottomAnchor constraintEqualToAnchor:self.gridClipView.superview.bottomAnchor
                                                       constant:-kCCNGridEdgePadding],
        [self.gridClipView.leftAnchor constraintEqualToAnchor:self.gridClipView.superview.leftAnchor
                                                     constant:kCCNGridClipInset],
        [self.gridClipView.rightAnchor constraintEqualToAnchor:self.gridClipView.superview.rightAnchor
                                                      constant:-kCCNGridClipInset],

        [self.scrollView.topAnchor constraintEqualToAnchor:self.gridClipView.topAnchor],
        [self.scrollView.bottomAnchor constraintEqualToAnchor:self.gridClipView.bottomAnchor],
        [self.scrollView.leftAnchor constraintEqualToAnchor:self.gridClipView.leftAnchor],
        [self.scrollView.rightAnchor constraintEqualToAnchor:self.gridClipView.rightAnchor],
    ]];
}

// MARK: - Helper

- (void)updateDataSourceWithCompletion:(CCNChannelGridViewDataSourceUpdatedCompletion)completion {
    let currentLiveChannels    = self.channels[@(CCNChannelSectionLive)];
    let currentOfflineChannels = self.channels[@(CCNChannelSectionOffline)];

    let currentChannels = CCNChannelManager.sharedManager.channelsForCurrentFilterCriteria;
    let newLiveChannels    = currentChannels[@(CCNChannelSectionLive)];
    let newOfflineChannels = currentChannels[@(CCNChannelSectionOffline)];

    let itemsToDelete      = NSMutableSet.new;
    let itemsToInsert      = NSMutableSet.new;


    // All Deletions
    for ( NSInteger idx = 0; idx < currentLiveChannels.count; idx++ ) {
        let entry = currentLiveChannels[idx];
        if ([newLiveChannels containsObject:entry] == NO) {
            [itemsToDelete addObject:[NSIndexPath indexPathForItem:idx inSection:CCNChannelSectionLive]];
        }
    }
    for ( NSInteger idx = 0; idx < currentOfflineChannels.count; idx++ ) {
        let entry = currentOfflineChannels[idx];
        if ([newOfflineChannels containsObject:entry] == NO) {
            [itemsToDelete addObject:[NSIndexPath indexPathForItem:idx inSection:CCNChannelSectionOffline]];
        }
    }


    // All Inserts
    for ( NSInteger idx = 0; idx < newLiveChannels.count; idx++ ) {
        let entry = newLiveChannels[idx];
        if ([currentLiveChannels containsObject:entry] == NO) {
            [itemsToInsert addObject:[NSIndexPath indexPathForItem:idx inSection:CCNChannelSectionLive]];
        }
    }
    for ( NSInteger idx = 0; idx < newOfflineChannels.count; idx++ ) {
        let entry = newOfflineChannels[idx];
        if ([currentOfflineChannels containsObject:entry] == NO) {
            [itemsToInsert addObject:[NSIndexPath indexPathForItem:idx inSection:CCNChannelSectionOffline]];
        }
    }

    if (completion) {
        completion([NSSet setWithSet:itemsToDelete], [NSSet setWithSet:itemsToInsert]);
    }
}

- (void)updateCollectionViewWithItemsToDelete:(NSSet *)itemsToDelete itemsToInsert:(NSSet *)itemsToInsert {
    let updated = CCNChannelManager.sharedManager.channelsForCurrentFilterCriteria;

    @weakify(self);
    dispatch_async(dispatch_get_main_queue(), ^{
        @strongify(self);

        [self applyChannels:updated otherwise:^{
            @strongify(self);

            // Through the animator, which is what makes a switch between the two views a movement
            // rather than a redraw. It is safe here and nowhere else: this runs only where the live
            // section is neither arriving nor leaving, so nothing else is moving at the same time.
            // Measured against a travelling layout, an animated batch update eases the row to a stop
            // and then jumps it 33 points in a single frame when the shorter of the two ends.
            //
            // The difference is the whole of the change. Reloading the live section on top of it, as
            // this used to, threw the section away and built it again on every update, and it is the
            // combination AppKit aborts on where the numbers do not add up.
            [self.collectionView.animator performBatchUpdates:^{
                [self.collectionView deleteItemsAtIndexPaths:itemsToDelete];
                [self.collectionView insertItemsAtIndexPaths:itemsToInsert];

            } completionHandler:nil];
        }];
    });
}

- (void)updateHeaderViews {
    [self updateHeaderViewForSection:CCNChannelSectionLive];
    [self updateHeaderViewForSection:CCNChannelSectionOffline];
}

// How many streams are live in a list of channels, which is what decides whether the live section is
// there at all.
- (NSUInteger)liveCountIn:(NSDictionary *)channels {
    return ((NSArray *)channels[@(CCNChannelSectionLive)]).count;
}

/**
 Takes a fresh list of channels, carrying the live section in or out where that is what changed.

 The section travels rather than appearing and disappearing, and whilst it travels the grid keeps the
 list it had: the stream that has just gone offline has to stay on screen until it is out of the
 window. Only when it has left does the new list go in.

 @param updated    The channels to show.
 @param fallback   Run instead of a reload where the live section is not arriving or leaving, which is
                   every ordinary update. May be nil, in which case the grid is reloaded.
 */
- (void)applyChannels:(NSDictionary *)updated otherwise:(void (^)(void))fallback {
    let layout = (CCNChannelGridFlowLayout *)self.collectionView.collectionViewLayout;
    let liveBefore = [self liveCountIn:self.channels];
    let liveAfter = [self liveCountIn:updated];

    @weakify(self);
    void (^apply)(void) = ^{
        @strongify(self);
        self.channels = updated;
        [self.collectionView reloadData];
        [self updateHeaderViews];
    };

    if ((liveBefore > 0) == (liveAfter > 0)) {
        self.channels = updated;
        if (fallback) {
            fallback();
        }
        else {
            [self.collectionView reloadData];
        }
        [self updateHeaderViews];

        return;
    }

    if (liveAfter == 0) {
        [layout collapseLiveSectionWithCompletion:^{
            apply();
            [layout resetLiveSection];
        }];

        return;
    }

    [layout revealLiveSectionWithChange:apply];
}

- (void)updateHeaderViewForSection:(NSUInteger)section {
    let indexPath = [NSIndexPath indexPathForItem:0 inSection:section];
    let header = (CCNChannelGridSectionHeaderView *)[self.collectionView supplementaryViewForElementKind:NSCollectionElementKindSectionHeader atIndexPath:indexPath];
    if ([header isKindOfClass:CCNChannelGridSectionHeaderView.class]) {
        [self configureHeaderView:header forIndexPath:indexPath];
    }
}

// Both the data source and every later update come through here, so a header that is built and one
// that is refreshed can never end up showing different things.
- (void)configureHeaderView:(CCNChannelGridSectionHeaderView *)header forIndexPath:(NSIndexPath *)indexPath {
    header.headerSection = indexPath.section;
    header.numberOfStreams = [self numberOfStreamsInSectionForIndexPath:indexPath];
}

- (NSUInteger)numberOfStreamsInSectionForIndexPath:(NSIndexPath *)indexPath {
    return self.channels[@(indexPath.section)].count;
}

// MARK: - Notifications

- (void)handlePushNotificationChannelStateUpdated:(NSNotification *)note {
    let userInfo = note.userInfo;

    let theChannelId = (NSString *)userInfo[kUserInfoChannelIdKey];
    let channelIndexPathOld = (NSIndexPath *)[self.channels indexPathForChannelWithId:theChannelId];

    if (!channelIndexPathOld) {
        return;
    }

    
    let channelManager = CCNChannelManager.sharedManager;
    let layout         = (CCNChannelGridFlowLayout *)self.collectionView.collectionViewLayout;
    let serialQueue    = dispatch_queue_create("com.cocoanaut.serial-queue", DISPATCH_QUEUE_SERIAL);


    @weakify(self);
    [channelManager updateWithCompletion:^{
        dispatch_async(serialQueue, ^{
            @strongify(self);

            let theChannel = [channelManager channelWithId:theChannelId];
            if (channelManager.channelFilterCriteria == CCNChannelFilterCriteriaSubscribed && ![PFUser.currentUser isSubscribedToChannel:theChannel]) {
                return;
            }

            // The list is read but not put in place yet. Where this change empties the live section,
            // the stream that has gone offline has to stay in the grid until it has left the window.
            let updated = channelManager.channelsForCurrentFilterCriteria;
            let channelIndexPathNew = (NSIndexPath *)[updated indexPathForChannelWithId:theChannelId];


            void (^disableHandler)(void) = ^{
                @strongify(self);
                let player = CCNPlayer.sharedInstance;
                if ([player.currentChannel isEqual:theChannel] && !theChannel.isLive) {
                    [player stop];
                }

                // A channel that has left the list altogether has no place to invalidate, and a set
                // built around nothing raises rather than staying empty.
                if (channelIndexPathNew) {
                    let ctx = NSCollectionViewFlowLayoutInvalidationContext.new;
                    [ctx invalidateSupplementaryElementsOfKind:CCNCollectionElementKindItemDetail
                                                  atIndexPaths:[NSSet setWithObject:channelIndexPathNew]];
                    [layout invalidateLayoutWithContext:ctx];
                }

                // Reloaded rather than described as one item leaving and another arriving. The whole
                // list has just been fetched again, so anything else that changed on the server in the
                // meantime is in it too, and a batch update claiming a single move against a list that
                // moved in several places is one AppKit refuses outright: it counts the items before
                // and after and aborts where they disagree.
                //
                // Nothing is lost by reloading. What this is meant to look like is a cover leaving one
                // list and appearing in the other, with nothing travelling across the window.
                [self applyChannels:updated otherwise:nil];
            };

            dispatch_async(dispatch_get_main_queue(), ^{
                if (layout.selectedIndexPath) {
                    [self.collectionView.animator deselectItemsAtIndexPaths:[NSSet setWithArray:@[ layout.selectedIndexPath ]]];
                    [layout collapseDetailViewWithCompletion:^{
                        disableHandler();
                    }];
                }
                else {
                    disableHandler();
                }
            });
        });
    }];
}

// The list could not be fetched whilst the session was being refused, so it is fetched again now that
// there is one the server accepts.
- (void)handleUserSessionRecoveredNotification:(NSNotification *)note {
    @weakify(self);
    [CCNChannelManager.sharedManager updateWithCompletion:^{
        @strongify(self);
        self.channels = CCNChannelManager.sharedManager.channelsForCurrentFilterCriteria;

        dispatch_async(dispatch_get_main_queue(), ^{
            @strongify(self);
            [self.collectionView reloadData];
            [self updateHeaderViews];
            [(CCNChannelGridFlowLayout *)self.collectionView.collectionViewLayout resetLiveSection];
        });
    }];
}

// Every keystroke in the search field lands here, so the grid is rebuilt outright rather than through
// the insert and delete arithmetic the segment switch uses. That arithmetic assumes the two lists
// differ by whole entries, which stops being true once an arbitrary filter reorders what is left.
- (void)handleDidChangeChannelSearchTermNotification:(NSNotification *)note {
    @weakify(self);
    let reloadHandler = ^{
        @strongify(self);

        self.channels = CCNChannelManager.sharedManager.channelsForCurrentFilterCriteria;
        [self.collectionView reloadData];
        [self updateHeaderViews];
        [(CCNChannelGridFlowLayout *)self.collectionView.collectionViewLayout resetLiveSection];
    };

    [self closeOpenDetailViewThen:reloadHandler];
}

- (BOOL)collapseOpenDetailView {
    return [self closeOpenDetailViewThen:nil];
}

// Anything that changes which channels are on screen has to close an open detail view first. It
// belongs to an item that may be about to move or vanish, and the layout would go on animating
// against an index path that no longer points at anything.
//
// Deselecting and collapsing are two separate things: the selection belongs to the collection view and
// the expanded height to the layout, so both are told rather than one being left to follow the other.
- (BOOL)closeOpenDetailViewThen:(void (^)(void))handler {
    let layout = (CCNChannelGridFlowLayout *)self.collectionView.collectionViewLayout;
    if (!layout.selectedIndexPath) {
        if (handler) {
            handler();
        }
        return NO;
    }

    [self.collectionView deselectAll:self];
    [layout collapseDetailViewWithCompletion:handler];

    return YES;
}

- (void)handleDidChangeChannelFilterCriteriaNotification:(NSNotification *)note {
    @weakify(self);
    let transitionHandler = ^{
        @strongify(self);
        [self updateDataSourceWithCompletion:^(NSSet<NSIndexPath *> *itemsToDelete, NSSet<NSIndexPath *> *itemsToInsert) {
            @strongify(self);
            [self updateCollectionViewWithItemsToDelete:itemsToDelete itemsToInsert:itemsToInsert];
        }];
    };

    [self closeOpenDetailViewThen:transitionHandler];
}

// MARK: - Custom Accessors

- (NSArray<CCNChannel *> *)liveChannels {
    return self.channels[@(CCNChannelSectionLive)];
}

- (NSArray<CCNChannel *> *)offlineChannels {
    return self.channels[@(CCNChannelSectionOffline)];
}

// MARK: - NSCollectionViewDelegate

- (void)collectionView:(NSCollectionView *)collectionView didSelectItemsAtIndexPaths:(NSSet<NSIndexPath *> *)indexPaths {
    let layout = collectionView.collectionViewLayout;
    let selectedIndexPath = indexPaths.allObjects.firstObject;
    [layout expandDetailViewAtIndexPath:selectedIndexPath completion:nil];
}

- (void)collectionView:(NSCollectionView *)collectionView didDeselectItemsAtIndexPaths:(NSSet<NSIndexPath *> *)indexPaths {
    [collectionView.collectionViewLayout collapseDetailViewWithCompletion:nil];
}

// A section with nothing in it has nothing to count, so it carries no header at all rather than one
// announcing a nought. Where the live section is on its way out it still has its stream, and so still
// its header, which is what lets the two leave together.
- (NSSize)collectionView:(NSCollectionView *)collectionView layout:(NSCollectionViewLayout *)collectionViewLayout referenceSizeForHeaderInSection:(NSInteger)section {
    let indexPath = [NSIndexPath indexPathForItem:0 inSection:section];
    if ([self numberOfStreamsInSectionForIndexPath:indexPath] == 0) {
        return NSZeroSize;
    }

    return NSMakeSize(CGFLOAT_MAX, kSectionHeaderHeight);
}

// MARK: - NSCollectionViewDataSource

- (NSInteger)collectionView:(NSCollectionView *)collectionView numberOfItemsInSection:(NSInteger)section {
    return self.channels[@(section)].count;
}

- (NSInteger)numberOfSectionsInCollectionView:(NSCollectionView *)collectionView {
    return self.channels.count;
}

- (NSView *)collectionView:(NSCollectionView *)collectionView viewForSupplementaryElementOfKind:(NSString *)elementKind atIndexPath:(NSIndexPath *)indexPath {
    // Section Header
    if ([elementKind isEqualToString:NSCollectionElementKindSectionHeader]) {
        let header = (CCNChannelGridSectionHeaderView *)[collectionView makeSupplementaryViewOfKind:elementKind withIdentifier:kHeaderIdentifier forIndexPath:indexPath];
        [self configureHeaderView:header forIndexPath:indexPath];
        return header;
    }

    // Channel Detail
    else if ([elementKind isEqualToString:CCNCollectionElementKindItemDetail]) {
        let channel = [self.channels[@(indexPath.section)] objectAtIndex:indexPath.item];
        CCNChannelGridItemDetailView *detailedView = (CCNChannelGridItemDetailView *)[collectionView makeSupplementaryViewOfKind:elementKind withIdentifier:kItemDetailViewIdentifier forIndexPath:indexPath];
        detailedView.channel  = channel;
        detailedView.delegate = self;

        [detailedView bind:CCNSelectedItemFrameKeyPath
                  toObject:collectionView.collectionViewLayout
               withKeyPath:CCNSelectedItemFrameKeyPath
                   options:(@{ NSContinuouslyUpdatesValueBindingOption : @(YES) })];

        return detailedView;
    }

    return NSView.new;
}

- (NSCollectionViewItem *)collectionView:(NSCollectionView *)collectionView itemForRepresentedObjectAtIndexPath:(NSIndexPath *)indexPath {
    let theChannel = [self.channels[@(indexPath.section)] objectAtIndex:indexPath.item];

    let item = (CCNChannelGridItem *)[collectionView makeItemWithIdentifier:kItemIdentifier forIndexPath:indexPath];
    item.channel = theChannel;
    item.delegate = self;

    [item.imageView setImageFromURL:theChannel.coverartThumbnail200URL
                        placeholder:NSImage.channelPlaceholder
                           animated:YES];

    return item;
}

// MARK: - CCNChannelGridItemDelegate

- (void)handlePlayPauseActionForGridItem:(CCNChannelGridItem *)gridItem {
    [CCNPlayer.sharedInstance setupPlayerWithChannel:gridItem.channel];
}

- (void)handleSubscribeActionForGridItem:(CCNChannelGridItem *)gridItem {
    [PFUser.currentUser toggleSubscriptionForChannel:gridItem.channel];

    let nc = NSNotificationCenter.defaultCenter;
    [nc postNotificationName:CCNChannelSubscriptionUpdatedNotification object:gridItem.channel];
}

// MARK: - CCNChannelGridItemDetailViewDelegate

- (void)gridItemDetailViewShouldClose:(CCNChannelGridItemDetailView *)detailView {
    [self collapseOpenDetailView];
}

@end
