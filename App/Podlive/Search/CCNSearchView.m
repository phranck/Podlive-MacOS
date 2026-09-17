//
//  Created by Frank Gregor on 03.03.20.
//  Copyright © 2020 cocoa:naut. All rights reserved.
//

#import "CCNSearchView.h"

#import "NSFont+Podlive.h"
#import "NSView+Podlive.h"

@interface CCNSearchView ()
@property (nonatomic, strong) NSSearchField *searchField;
@end

@implementation CCNSearchView

- (instancetype)init {
    self = [super init];
    if (!self) return nil;

    self.translatesAutoresizingMaskIntoConstraints = NO;
    self.wantsLayer = YES;
    [self addVibrancyBlendingMode:NSVisualEffectBlendingModeWithinWindow];

    [self setupUI];
    [self setupConstraints];

    return self;
}

- (void)setupUI {
    let searchField = NSSearchField.new;
    searchField.translatesAutoresizingMaskIntoConstraints = NO;
    searchField.font = [NSFont fontWithName:NSFont.podliveRegularFontName size:15.0];
    searchField.placeholderString = NSLocalizedString(@"Search podcasts", @"Search Field Placeholder");

    self.searchField = searchField;
    [self addSubview:self.searchField];
}

- (void)setupConstraints {
    [NSLayoutConstraint activateConstraints:@[
        [self.searchField.centerYAnchor constraintEqualToAnchor:self.centerYAnchor],
        [self.searchField.leftAnchor constraintEqualToAnchor:self.leftAnchor constant:kOuterEdgeMargin],
        [self.searchField.rightAnchor constraintEqualToAnchor:self.rightAnchor constant:-kOuterEdgeMargin],
    ]];
}

@end
