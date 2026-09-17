//
//  Created by Nacho Soto on 8/6/12.
//  Copyright (c) 2012 Nacho Soto. All rights reserved.
//

#import "NSBKeyframeAnimation.h"

@implementation NSBKeyframeAnimation

+ (NSArray *)valuesForFunction:(NSBKeyframeAnimationFunction)function
                    startValue:(double)startValue
                      endValue:(double)endValue
                      duration:(NSTimeInterval)duration
{
    NSUInteger steps = (NSUInteger)ceil(kNSBKeyframeAnimationFPS * duration) + 2;

    NSMutableArray *valueArray = [NSMutableArray arrayWithCapacity:steps];

    const double increment = 1.0 / (double)(steps - 1);

    double progress = 0.0,
           v = 0.0,
           value = 0.0;

    for (NSUInteger step = 0; step < steps; step++)
    {
        // The easing functions work in milliseconds and normalise to a 0 to 1 range, so the caller's
        // own start and end values are applied afterwards.
        v = function(duration * progress * 1000, 0, 1, duration * 1000);
        value = startValue + v * (endValue - startValue);

        [valueArray addObject:[NSNumber numberWithDouble:value]];

        progress += increment;
    }

    return [NSArray arrayWithArray:valueArray];
}

@end
