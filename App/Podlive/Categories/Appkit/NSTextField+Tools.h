//
//  Created by Frank Gregor on 12/02/15.
//  Copyright (c) 2015 cocoa:naut. All rights reserved.
//

@interface NSTextField (Tools)

/**
 A text field that reads as a label: no border, no background, neither editable nor selectable, and
 laid out by constraints.

 Font, colour, alignment and line count stay with the caller, because every place that shows a label
 wants those differently.
 */
+ (nonnull instancetype)podliveLabel;

- (void)setStringValue:(NSString *_Nonnull)stringValue animated:(BOOL)animated;
- (void)setAttributedStringValue:(NSAttributedString *_Nonnull)attributedStringValue animated:(BOOL)animated;
- (BOOL)containsValidURL;

@end
