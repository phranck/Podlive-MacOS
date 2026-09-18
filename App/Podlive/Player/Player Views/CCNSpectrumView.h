//
//  Created by Frank Gregor on 18/09/2026.
//  Copyright © 2026 cocoa:naut. All rights reserved.
//

NS_ASSUME_NONNULL_BEGIN

/// A row of bars showing how loud each band of what is playing is, from low on the left to high on the right.
@interface CCNSpectrumView : NSView

/// One figure per bar, each from 0 to 1. Setting it draws; an empty array leaves the row at rest.
@property (nonatomic, copy) NSArray<NSNumber *> *bands;

/// What the bars are drawn in. The player hands this over, so the row belongs to the bar it sits in
/// rather than deciding a colour of its own. Nil leaves it in the colour text is drawn in.
@property (nullable, nonatomic, strong) NSColor *tintColor;

/// How wide a single bar is drawn, in points. Nought lets each bar fill the room it is given, which is
/// what the player bar wants; a figure makes the row a comb of that thickness, spread over the width it
/// has.
@property (nonatomic, assign) CGFloat barWidth;

@end

NS_ASSUME_NONNULL_END
