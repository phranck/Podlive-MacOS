//
//  Created by Frank Gregor on 03/03/2017.
//  Copyright © 2017 cocoa:naut. All rights reserved.
//

typedef CCNChannelListSection CCNHeaderType;

/// The header above a grid section, showing how many streams are in it.
@interface CCNChannelGridSectionHeaderView : NSView <NSCollectionViewElement>

@property (nonatomic) CCNHeaderType headerSection;
@property (nonatomic) NSInteger numberOfStreams;

@end
