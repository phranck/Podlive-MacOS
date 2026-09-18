//
//  Created by Frank Gregor on 11/03/2017.
//  Copyright © 2017 cocoa:naut. All rights reserved.
//
//  http://en.gravatar.com/site/implement/images/

#import "NSButton+Tools.h"

NS_ASSUME_NONNULL_BEGIN

@interface CCNLoginLogoutButton : NSButton

/// @param image A photograph, or nil for a button that is to show a symbol instead.
+ (instancetype)buttonWithImage:(nullable NSImage *)image actionHandler:(CCNButtonActionhandler)actionHandler;

/**
 The symbol standing in for somebody who has no picture of their own, by name.

 Kept apart from -image, which is for a photograph, because the two are drawn differently: a symbol is
 drawn by its mark and follows whether the window is in front, the way the search button beside it
 does, whilst a photograph is drawn to fill the circle.
 */
@property (nonatomic, copy, nullable) NSString *symbolName;
+ (instancetype)buttonWithTitle:(NSString *)title image:(NSImage *)image actionHandler:(CCNButtonActionhandler)actionHandler NS_UNAVAILABLE;
+ (instancetype)buttonWithTitle:(NSString *)title actionHandler:(CCNButtonActionhandler)actionHandler NS_UNAVAILABLE;
+ (instancetype)checkboxWithTitle:(NSString *)title actionHandler:(CCNButtonActionhandler)actionHandler NS_UNAVAILABLE;
+ (instancetype)radioButtonWithTitle:(NSString *)title actionHandler:(CCNButtonActionhandler)actionHandler NS_UNAVAILABLE;


@end

NS_ASSUME_NONNULL_END
