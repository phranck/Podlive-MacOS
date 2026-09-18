//
//  Created by Frank Gregor on 18/09/2026.
//  Copyright © 2026 cocoa:naut. All rights reserved.
//

/// One choice in a CCNSegmentedControl: a symbol to show and a word for what it does.
@interface CCNSegmentedControlSegment : NSObject

/**
 @param symbolName The SF Symbol drawn in the segment.
 @param label      What the segment does, shown as its tooltip and read out by VoiceOver.
 */
+ (instancetype)segmentWithSymbolName:(NSString *)symbolName label:(NSString *)label;

@property (nonatomic, copy, readonly) NSString *symbolName;
@property (nonatomic, copy, readonly) NSString *label;

/// Whether it can be chosen. A segment that cannot is drawn faintly rather than left out. Default YES.
@property (nonatomic, assign, getter=isEnabled) BOOL enabled;

@end


/**
 A row of segments with one of them chosen, drawn the way the rest of the title bar is drawn.

 AppKit has NSSegmentedControl, and it is not this: that one puts a bezel around the whole row and
 draws its own idea of a selection, which on this system is glass and does not sit beside a round
 avatar. This draws one pill behind whichever segment is chosen, and slides it when the choice moves,
 so the eye follows the choice from where it was to where it went.

 Segments are given once, at build time, and the control lays them out evenly. Adding another is a
 matter of handing over one more.
 */
@interface CCNSegmentedControl : NSView

/**
 @param segments What there is to choose between, in the order they are shown. At least one.
 */
- (instancetype)initWithSegments:(NSArray<CCNSegmentedControlSegment *> *)segments NS_DESIGNATED_INITIALIZER;
- (instancetype)initWithFrame:(NSRect)frameRect NS_UNAVAILABLE;
- (instancetype)initWithCoder:(NSCoder *)coder NS_UNAVAILABLE;

@property (nonatomic, copy, readonly) NSArray<CCNSegmentedControlSegment *> *segments;

/// Which one is chosen. Setting it slides the pill; use -setSelectedIndex:animated: to put it there.
@property (nonatomic, assign) NSInteger selectedIndex;

/**
 @param selectedIndex The segment to choose. Out of range or disabled, nothing happens.
 @param animated      Whether the pill travels. A control being set up puts it in place without one.
 */
- (void)setSelectedIndex:(NSInteger)selectedIndex animated:(BOOL)animated;

/// Run when somebody chooses a segment, never when the choice is set from code.
@property (nonatomic, copy) void (^selectionHandler)(NSInteger selectedIndex);

@end
