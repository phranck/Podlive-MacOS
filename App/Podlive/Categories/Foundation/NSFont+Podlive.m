//
//  Created by Frank Gregor on 31/05/2017.
//  Copyright © 2017 cocoa:naut. All rights reserved.
//

#import "NSFont+Podlive.h"
#import "Podlive-Swift.h"

// The names live in PodliveSwift/Design/PodliveFont.swift and are read from there, so the app has one
// answer to which typeface it is set in rather than one per language.

@implementation NSFont (Podlive)

+ (NSString *)podliveRegularFontName    { return LWPodliveFont.regularName; }
+ (NSString *)podliveMediumFontName     { return LWPodliveFont.mediumName; }
+ (NSString *)podliveBoldFontName       { return LWPodliveFont.boldName; }

@end
