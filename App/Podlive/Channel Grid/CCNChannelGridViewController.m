//
//  Created by Frank Gregor on 28/02/2017.
//  Copyright © 2017 cocoa:naut. All rights reserved.
//

#import "CCNChannelGridViewController.h"
#import "CCNChannelGridSectionHeaderView.h"
#import "CCNChannelGridItemDetailView.h"
#import "CCNChannelGridItem.h"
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


@interface CCNChannelGridViewController () <NSCollectionViewDelegate, NSCollectionViewDataSource, CCNChannelGridItemDelegate, CCNChannelGridItemDetailViewDelegate> {
    CGFloat _additionalTopInset;
    CGFloat _additionalBottomInset;
}
@property (nonatomic, strong) NSScrollView *scrollView;
@property (nonatomic, strong) NSLayoutConstraint *scrollViewTopConstraint;
@property (nonatomic, strong) NSLayoutConstraint *scrollViewBottomConstraint;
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

// The window draws its content behind the title bar and the toolbar, and how much they cover is not
// settled when the grid is first laid out: it arrives as zero, then 32, then 52. Reading it and
// hoping for another layout pass afterwards leaves the top of the grid under the toolbar whenever the
// toolbar settles last. The window maintains a layout guide for exactly this area, so the grid is
// pinned to that and follows it through full screen and toolbar changes without arithmetic.
- (void)viewDidAppear {
    [super viewDidAppear];

    [self attachScrollViewToContentLayoutGuide];
}

// -populateMainWindow in CCNApplicationDelegate can put this controller into a freshly built window,
// so the constraint is rebuilt rather than kept: a guide belongs to the window it came from.
- (void)attachScrollViewToContentLayoutGuide {
    let window = self.view.window;
    if (!window) {
        return;
    }

    self.scrollViewTopConstraint.active = NO;

    let contentLayoutGuide = (NSLayoutGuide *)window.contentLayoutGuide;
    self.scrollViewTopConstraint = [self.scrollView.topAnchor constraintEqualToAnchor:contentLayoutGuide.topAnchor
                                                                            constant:_additionalTopInset];
    self.scrollViewTopConstraint.active = YES;
}

- (void)setAdditionalTopInset:(CGFloat)inset animated:(BOOL)animated {
    if (_additionalTopInset == inset) {
        return;
    }

    _additionalTopInset = inset;
    [self setConstraint:self.scrollViewTopConstraint toConstant:_additionalTopInset animated:animated];
}

- (void)setAdditionalBottomInset:(CGFloat)inset {
    if (_additionalBottomInset == inset) {
        return;
    }

    _additionalBottomInset = inset;

    // The scroll view keeps its full height so the podcasts pass behind the player, and the room is
    // made inside it. The scroller is inset by the same amount, otherwise its knob ends up underneath
    // the player where nobody can reach it.
    var contentInsets = self.scrollView.contentInsets;
    contentInsets.bottom = inset;
    self.scrollView.contentInsets = contentInsets;

    var scrollerInsets = self.scrollView.scrollerInsets;
    scrollerInsets.bottom = inset;
    self.scrollView.scrollerInsets = scrollerInsets;
}

// Going through the animator proxy joins whatever NSAnimationContext group the caller has open, so
// the grid moves on the same timeline as whatever is claiming the space rather than on its own.
- (void)setConstraint:(NSLayoutConstraint *)constraint toConstant:(CGFloat)constant animated:(BOOL)animated {
    if (animated) {
        constraint.animator.constant = constant;
    }
    else {
        constraint.constant = constant;
    }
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
    self.scrollView = scrollView;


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
    [self.view addSubview:self.scrollView];
}

- (void)setupConstraints {
    self.scrollViewBottomConstraint = [self.scrollView.bottomAnchor constraintEqualToAnchor:self.scrollView.superview.bottomAnchor];

    // The top is pinned in -viewDidAppear instead, against the window's content layout guide.
    [NSLayoutConstraint activateConstraints:@[
        self.scrollViewBottomConstraint,
        [self.scrollView.leftAnchor constraintEqualToAnchor:self.scrollView.superview.leftAnchor],
        [self.scrollView.rightAnchor constraintEqualToAnchor:self.scrollView.superview.rightAnchor],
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
    self.channels = CCNChannelManager.sharedManager.channelsForCurrentFilterCriteria;

    @weakify(self);
    dispatch_async(dispatch_get_main_queue(), ^{
        [self.collectionView.animator performBatchUpdates:^{
            @strongify(self);
            [self.collectionView deleteItemsAtIndexPaths:itemsToDelete];
            [self.collectionView insertItemsAtIndexPaths:itemsToInsert];
            [self.collectionView reloadSections:[NSIndexSet indexSetWithIndex:0]];

        } completionHandler:^(BOOL finished) {
            @strongify(self);
            [self updateHeaderViews];
        }];
    });
}

- (void)updateHeaderViews {
    [self updateHeaderViewForSection:0];
    [self updateHeaderViewForSection:1];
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
    header.placeholderText = [self placeholderTextForIndexPath:indexPath];
}

- (NSString *)placeholderTextForIndexPath:(NSIndexPath *)indexPath {
    if (![self showNoStreamHeaderForIndexPath:indexPath]) {
        return nil;
    }

    return (CCNChannelManager.sharedManager.channelFilterCriteria == CCNChannelFilterCriteriaAvailable
            ? NSLocalizedString(@"unfortunately, no live stream...", nil)
            : NSLocalizedString(@"unfortunately, no favorite live stream...", nil));
}

- (NSUInteger)numberOfStreamsInSectionForIndexPath:(NSIndexPath *)indexPath {
    return self.channels[@(indexPath.section)].count;
}

- (BOOL)showNoStreamHeaderForIndexPath:(NSIndexPath *)indexPath {
    let numberOfStreams = [self numberOfStreamsInSectionForIndexPath:indexPath];
    return (indexPath.section == CCNChannelSectionLive && numberOfStreams == 0);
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

            self.channels = channelManager.channelsForCurrentFilterCriteria;
            let channelIndexPathNew = (NSIndexPath *)[self.channels indexPathForChannelWithId:theChannelId];


            void (^disableHandler)(void) = ^{
                @strongify(self);
                let player = CCNPlayer.sharedInstance;
                if ([player.currentChannel isEqual:theChannel] && !theChannel.isLive) {
                    [player stop];
                }

                let ctx = NSCollectionViewFlowLayoutInvalidationContext.new;
                let indexPaths = [NSSet setWithObject:channelIndexPathNew];
                [ctx invalidateSupplementaryElementsOfKind:CCNCollectionElementKindItemDetail atIndexPaths:indexPaths];
                [layout invalidateLayoutWithContext:ctx];

                // The headers take their new contents first, so the placeholder starts fading whilst
                // the batch update below moves the item and the layout settles the section heights.
                // Everything below then slides rather than jumping into place.
                [self updateHeaderViews];

                [self.collectionView.animator performBatchUpdates:^{
                    [self.collectionView moveItemAtIndexPath:channelIndexPathOld toIndexPath:channelIndexPathNew];
                } completionHandler:nil];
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

- (NSSize)collectionView:(NSCollectionView *)collectionView layout:(NSCollectionViewLayout *)collectionViewLayout referenceSizeForHeaderInSection:(NSInteger)section {
    let indexPath = [NSIndexPath indexPathForItem:0 inSection:section];
    return ([self showNoStreamHeaderForIndexPath:indexPath] ? NSMakeSize(CGFLOAT_MAX, 120.0) : NSMakeSize(CGFLOAT_MAX, 40.0));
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
