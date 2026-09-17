//
//  Created by Nacho Soto on 8/6/12.
//  Copyright (c) 2012 Nacho Soto. All rights reserved.
//

#import <QuartzCore/QuartzCore.h>
#import "NSBKeyframeAnimationFunctions.h"

// How many values are produced per second of animation. The easing sits in the sampled values, so a
// consumer steps through them one per frame without interpolating further.
static const NSUInteger kNSBKeyframeAnimationFPS = 60;

@interface NSBKeyframeAnimation : CAKeyframeAnimation

/**
 Samples `function` over `duration` and returns the interpolated values from `startValue` to
 `endValue`, one per frame.

 The grid layout steps through the result frame by frame to expand and collapse its detail view,
 which is why the values come out as an array rather than as a ready-made CAAnimation.

 @param function   The easing function to sample.
 @param startValue The value at progress 0.
 @param endValue   The value at progress 1.
 @param duration   How long the animation runs, in seconds.
 @return An array of NSNumber, `ceil(60 * duration) + 2` entries long.
 */
+ (NSArray *)valuesForFunction:(NSBKeyframeAnimationFunction)function
                    startValue:(double)startValue
                      endValue:(double)endValue
                      duration:(NSTimeInterval)duration;

@end
