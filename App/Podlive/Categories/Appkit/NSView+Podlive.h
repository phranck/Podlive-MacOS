//
//  Created by Frank Gregor on 05.01.15.
//  Copyright (c) 2015 cocoa:naut. All rights reserved.
//

@interface NSView (Podlive)

// MARK: - Managing Views
// -hasSubView: and -bringSubViewToFront: live in the NSView (CCNNavigationController) category,
// which is the only thing that uses them. Declaring them here as well would put two implementations
// of the same selector on NSView and leave it to the linker which one runs.
- (void)addVibrancyBlendingMode:(NSVisualEffectBlendingMode)mode;

@property (nullable, nonatomic, strong) NSColor *backgroundColor;

@end
