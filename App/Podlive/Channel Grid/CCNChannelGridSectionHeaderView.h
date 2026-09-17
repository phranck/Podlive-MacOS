//
//  Created by Frank Gregor on 03/03/2017.
//  Copyright © 2017 cocoa:naut. All rights reserved.
//

typedef CCNChannelListSection CCNHeaderType;

/**
 The header above a grid section.

 It shows one of two things: the number of streams in the section, or a placeholder for a section
 that has nothing in it. Both live in this one view rather than in two, because a collection view
 cannot turn one supplementary view class into another and the grid would have to be rebuilt outright
 to swap them, which it cannot do smoothly.
 */
@interface CCNChannelGridSectionHeaderView : NSView <NSCollectionViewElement>

@property (nonatomic) CCNHeaderType headerSection;
@property (nonatomic) NSInteger numberOfStreams;

/**
 Shown in place of the stream count whilst the section is empty, together with an icon.

 Set it to nil to show the count again. The two cross-fade, so a section filling up or emptying reads
 as one movement rather than as a swap.
 */
@property (nullable, nonatomic, copy) NSString *placeholderText;

@end
