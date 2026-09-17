//
//  Created by Frank Gregor on 03.03.20.
//  Copyright © 2020 cocoa:naut. All rights reserved.
//

#import <Cocoa/Cocoa.h>

NS_ASSUME_NONNULL_BEGIN

/**
 The bar that slides in above the channel grid and holds the search field.

 The view owns no behaviour of its own. CCNSearchViewController takes the field's delegate and turns
 what is typed into a filter.
 */
@interface CCNSearchView : NSView

@property (nonatomic, readonly) NSSearchField *searchField;

@end

NS_ASSUME_NONNULL_END
