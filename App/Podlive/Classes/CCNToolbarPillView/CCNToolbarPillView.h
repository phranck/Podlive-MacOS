//
//  Created by Frank Gregor on 18/09/2026.
//  Copyright © 2026 cocoa:naut. All rights reserved.
//

typedef NS_ENUM(NSInteger, CCNToolbarPillStyle) {
    /// What a chosen control stands on, at the full weight of the material.
    CCNToolbarPillStyleSelection = 0,

    /// What the pointer leaves behind it, which is the same surface held back.
    CCNToolbarPillStyleHover = 1
};


/**
 The rounded surface a control in the title bar stands on whilst it is chosen or hovered.

 It is a material rather than a colour, so it takes on what lies behind it the way the title bar itself
 does. A flat fill sat on that frosted bar as a patch of paint.

 Callers set its shape through -cornerRadius and place it by its frame, because what lies over it moves
 it about: the choice slides from one segment to the next and the search widens.
 */
@interface CCNToolbarPillView : NSView

+ (instancetype)pillViewWithStyle:(CCNToolbarPillStyle)style;

/// How round the corners are. Half the height makes a capsule, which is what the title bar uses.
@property (nonatomic, assign) CGFloat cornerRadius;

@end
