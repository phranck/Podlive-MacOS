//
//  Created by Frank Gregor on 03.03.20.
//  Copyright © 2020 cocoa:naut. All rights reserved.
//

#import "CCNSearchViewController.h"
#import "CCNSearchViewController_Private.h"
#import "CCNSearchView.h"

const CGFloat kCCNSearchViewHeight = 56.0;

@interface CCNSearchViewController () <NSSearchFieldDelegate>
@property (nonatomic, readonly) CCNSearchView *contentView;
@end

@implementation CCNSearchViewController

- (void)loadView {
    self.view = CCNSearchView.new;
    self.isVisible = NO;
}

- (void)viewDidLoad {
    [super viewDidLoad];

    self.contentView.searchField.delegate = self;
}

// MARK: - Public API

- (void)beginEditing {
    [self.view.window makeFirstResponder:self.contentView.searchField];
}

- (void)reset {
    self.contentView.searchField.stringValue = @"";
    CCNChannelManager.sharedManager.searchTerm = nil;
}

// MARK: - Custom Accessors

- (CCNSearchView *)contentView {
    return (CCNSearchView *)self.view;
}

// MARK: - NSSearchFieldDelegate

- (void)controlTextDidChange:(NSNotification *)note {
    CCNChannelManager.sharedManager.searchTerm = self.contentView.searchField.stringValue;
}

- (BOOL)control:(NSControl *)control textView:(NSTextView *)textView doCommandBySelector:(SEL)commandSelector {
    // Without this the field editor takes Escape for itself and only empties the field, which leaves
    // the bar sitting open with nothing in it.
    if (commandSelector == @selector(cancelOperation:)) {
        if ([self.delegate respondsToSelector:@selector(searchViewControllerWantsDismissal:)]) {
            [self.delegate searchViewControllerWantsDismissal:self];
        }
        return YES;
    }

    return NO;
}

@end
