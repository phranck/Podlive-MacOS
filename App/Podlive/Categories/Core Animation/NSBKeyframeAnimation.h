//
//  Created by Nacho Soto on 8/6/12.
//  Copyright (c) 2012 Nacho Soto. All rights reserved.
//

#import <QuartzCore/QuartzCore.h>
#import "NSBKeyframeAnimationFunctions.h"

typedef void(^NSBKeyframeAnimationCompletionBlock)(BOOL finished);

// Values are sampled at this rate, which is why the animations below use kCAAnimationLinear: the
// easing already sits in the sampled values.
static const NSUInteger kNSBKeyframeAnimationFPS = 60;

@interface NSBKeyframeAnimation : CAKeyframeAnimation

+ (id)animationWithKeyPath:(NSString *)keypath
                  duration:(NSTimeInterval)duration
                startValue:(double)startValue
                  endValue:(double)endValue
                  function:(NSBKeyframeAnimationFunction)function;

/**
 Samples `function` over `duration` and returns the interpolated values from `startValue` to
 `endValue`, one per frame.

 This is the single place the sampling happens. Both the animation itself and the category that
 drives a layout by hand read their values from here.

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

@property (nonatomic, strong) NSBKeyframeAnimationCompletionBlock completionBlock;

@end
